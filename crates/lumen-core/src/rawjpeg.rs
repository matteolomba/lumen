use std::cmp::min;
use std::collections::HashMap;
use std::path::{Path, PathBuf};

use crate::livephoto::{
    filename_match_key, LivePhotoClassificationOptions, PreflightWarning, UploadWorkItem,
};

pub const RAW_EXTENSIONS: &[&str] = &[
    "cr2", "cr3", "nef", "arw", "orf", "raf", "rw2", "pef", "sr2", "dng",
];

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RawJpegPair {
    pub raw_path: PathBuf,
    pub jpeg_path: PathBuf,
}

fn candidate_type(path: &Path) -> Option<&'static str> {
    let ext = path
        .extension()
        .and_then(|e| e.to_str())
        .unwrap_or("")
        .to_ascii_lowercase();
    match ext.as_str() {
        "jpg" | "jpeg" => Some("jpeg"),
        _ if RAW_EXTENSIONS.contains(&ext.as_str()) => Some("raw"),
        _ => None,
    }
}

/// Correlates remaining single-file work items by directory and filename stem.
/// Live Photo work items are already grouped and are left untouched.
pub fn pair_raw_jpeg_work(
    work: Vec<UploadWorkItem>,
    options: &LivePhotoClassificationOptions,
    mut warnings: Vec<PreflightWarning>,
) -> (Vec<UploadWorkItem>, Vec<PreflightWarning>) {
    #[derive(Default)]
    struct Candidates {
        raws: Vec<(usize, PathBuf)>,
        jpegs: Vec<(usize, PathBuf)>,
    }

    let mut candidates_map: HashMap<String, Candidates> = HashMap::new();
    for (index, item) in work.iter().enumerate() {
        let UploadWorkItem::Single { path, .. } = item else {
            continue;
        };
        match candidate_type(path) {
            Some("raw") => candidates_map
                .entry(filename_match_key(path))
                .or_default()
                .raws
                .push((index, path.clone())),
            Some("jpeg") => candidates_map
                .entry(filename_match_key(path))
                .or_default()
                .jpegs
                .push((index, path.clone())),
            _ => {}
        }
    }

    let mut pairs_by_index: HashMap<usize, RawJpegPair> = HashMap::new();
    let mut consumed: HashMap<usize, bool> = HashMap::new();
    for candidates in candidates_map.values() {
        if candidates.raws.len() == 1 && candidates.jpegs.len() == 1 {
            let (r_idx, r_path) = &candidates.raws[0];
            let (j_idx, j_path) = &candidates.jpegs[0];
            let pair_index = min(*r_idx, *j_idx);
            pairs_by_index.insert(
                pair_index,
                RawJpegPair {
                    raw_path: r_path.clone(),
                    jpeg_path: j_path.clone(),
                },
            );
            consumed.insert(*r_idx, true);
            consumed.insert(*j_idx, true);
            continue;
        }
        if !candidates.raws.is_empty() && !candidates.jpegs.is_empty() {
            let mut paths = Vec::new();
            for (_, p) in &candidates.raws {
                paths.push(p.clone());
            }
            for (_, j) in &candidates.jpegs {
                paths.push(j.clone());
            }
            warnings.push(PreflightWarning {
                paths,
                code: "ambiguous-raw-jpeg-pair".to_string(),
                message: "multiple RAW or JPEG candidates share one filename stem".to_string(),
            });
        }
    }

    let mut paired = Vec::with_capacity(work.len());
    for (index, item) in work.into_iter().enumerate() {
        if let Some(pair) = pairs_by_index.remove(&index) {
            paired.push(UploadWorkItem::RawJpeg {
                pair,
                account_email: options.default_account.clone(),
            });
            continue;
        }
        if consumed.get(&index).copied().unwrap_or(false) {
            continue;
        }
        paired.push(item);
    }
    (paired, warnings)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn single(path: &str) -> UploadWorkItem {
        UploadWorkItem::Single {
            path: PathBuf::from(path),
            account_email: "test@example.com".to_string(),
        }
    }

    fn options(pair_raw_jpeg: bool) -> LivePhotoClassificationOptions {
        LivePhotoClassificationOptions {
            enabled: false,
            pair_raw_jpeg,
            skip_incomplete: true,
            ignore_apple_metadata: false,
            default_account: "test@example.com".to_string(),
        }
    }

    #[test]
    fn pairs_same_folder_and_stem() {
        let work = vec![
            single("/photos/IMG_0001.NEF"),
            single("/photos/IMG_0001.JPG"),
            single("/photos/IMG_0002.JPG"),
        ];
        let (paired, warnings) = pair_raw_jpeg_work(work, &options(true), Vec::new());
        assert!(warnings.is_empty());
        assert_eq!(paired.len(), 2);
        match &paired[0] {
            UploadWorkItem::RawJpeg {
                pair,
                account_email,
            } => {
                assert_eq!(pair.raw_path, PathBuf::from("/photos/IMG_0001.NEF"));
                assert_eq!(pair.jpeg_path, PathBuf::from("/photos/IMG_0001.JPG"));
                assert_eq!(account_email, "test@example.com");
            }
            _ => panic!("expected RawJpeg pair"),
        }
        assert!(matches!(paired[1], UploadWorkItem::Single { .. }));
    }

    #[test]
    fn requires_same_directory() {
        let work = vec![single("/raw/IMG_0001.NEF"), single("/jpeg/IMG_0001.JPG")];
        let (paired, warnings) = pair_raw_jpeg_work(work, &options(true), Vec::new());
        assert!(warnings.is_empty());
        assert_eq!(paired.len(), 2);
        assert!(paired
            .iter()
            .all(|item| matches!(item, UploadWorkItem::Single { .. })));
    }

    #[test]
    fn ambiguous_candidates_stay_single() {
        let work = vec![
            single("/photos/IMG_0001.NEF"),
            single("/photos/IMG_0001.CR2"),
            single("/photos/IMG_0001.JPG"),
        ];
        let (paired, warnings) = pair_raw_jpeg_work(work, &options(true), Vec::new());
        assert_eq!(paired.len(), 3);
        assert_eq!(warnings.len(), 1);
        assert_eq!(warnings[0].code, "ambiguous-raw-jpeg-pair");
    }
}

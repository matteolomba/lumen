# Handoff: Lumen fork with RAW+JPEG features

Date: 2026-12-08
Next session focus: build and install on Windows, then validate RAW+JPEG grouping.

## 1. Obiettivo e stato

Goal: try Lumen, fork it, and port the extra RAW+JPEG features already built in the gotohp fork.

Done:
- Lumen tested from its Linux CLI release (`v2.1.1`, checksum verified).
- `matteolomba/lumen` created and populated with Lumen's `rust` history on `main`.
  - Not marked as a GitHub fork: Lumen is itself a fork of `xob0t/gotohp`, and GitHub returns the existing `matteolomba/gotohp` fork instead of creating a second fork in the same network.
- Ported to Lumen:
  - RAW+JPEG pairing by same directory and case-insensitive filename stem.
  - Batch `CreateMediaItems` commit with shared `estimatedCaptureTime` and filesystem timestamps.
  - Per-file progress card with separate JPEG and RAW bars.
  - "Update Existing Photos to RAW + JPEG" using `reconcileInfo` and the existing JPEG SHA-1.
  - AUTO album folder level (`0` = file folder, `1` = parent, ...).
  - GUI settings, Rust preferences and CLI flags.
- Windows build script added: `scripts/build-windows.ps1` plus `scripts/build-windows.cmd`.

Not done:
- A Windows installer was not produced on this Linux host. The Windows cross-build ran out of memory in this machine while compiling the `windows` crate.
- The Lumen GUI was not run on Windows.
- Real Google Photos grouping was not verified with an account.
- `RECONCILE_TYPE_VIDEO_ORIGINAL` for attaching RAW to an existing JPEG is the only available "original" reconcile type in the captured schema; server acceptance is unverified.

## 2. Evidenze e comandi eseguiti

Lumen Rust checks (Rust 1.90.0 installed with rustup, `PROTOC=/tmp/protoc/bin/protoc`):

```text
cargo +1.90.0 check -p lumen-core -p lumen-cli -p lumen-tauri
-> Finished dev profile (ok)

cargo +1.90.0 test -p lumen-core
-> 52 unit tests passed
-> 13 integration tests in mock_upload_flow passed
```

Lumen frontend:

```text
npm run build   -> ok (vite production build)
npm test        -> 12 files, 38 tests passed
npm run lint    -> 0 errors (pre-existing warnings only)
```

Windows cross-build attempt:

```text
cargo +1.90.0 xwin build --release --target x86_64-pc-windows-msvc -p lumen-tauri --bin lumen
-> failed compiling the `windows` crate (process terminated, likely memory pressure)
```

Confirmed limit: `free -h` showed about 2 GiB available on this host; many unrelated Docker containers were running.

PowerShell script: not executed on this host, because `pwsh` and `powershell` are not installed. Only manual review was possible.

Repository state:
- `https://github.com/matteolomba/lumen`
- Latest feature commit before this handoff: `3214b0c` (`feat: pair RAW and JPEG uploads`).
- `scripts/build-windows.ps1`, `scripts/build-windows.cmd` and this file are committed after that.

Gotohp fork:
- `https://github.com/matteolomba/gotohp`
- Fork `main`: `a071732` (upstream `1ca29b1` merged with the RAW+JPEG and album work).
- Local main has extra commits after the push; the fork is the durable copy.
- Uncommitted local deletions remain in the working tree (`build/*`, `.vscode/settings.json`). They were NOT committed: `version.go` embeds `build/windows/info.json` and the Wails packaging uses `build/`.

## 3. File coinvolti

Lumen core:
- `crates/lumen-core/src/rawjpeg.rs` - RAW/JPEG classification.
- `crates/lumen-core/src/livephoto.rs` - `UploadWorkItem::RawJpeg`, classification wrapper and options.
- `crates/lumen-core/src/upload.rs` - `process_raw_jpeg`, pair progress event, album folder level.
- `crates/lumen-core/src/api.rs` - modern batch/reconcile commits.
- `crates/lumen-core/src/config.rs` - new preferences.

Lumen CLI and Tauri:
- `crates/lumen-cli/src/cli.rs`
- `crates/lumen-tauri/src/commands.rs`
- `crates/lumen-tauri/src/models.rs`
- `crates/lumen-tauri/src/main.rs`

Lumen frontend:
- `frontend/src/SettingsPanel.vue`
- `frontend/src/components/ThreadProgress.vue`
- `frontend/src/utils/UploadManager.ts`
- `frontend/src/tauri-compat/configmanager.ts`
- `frontend/bindings/app/core/configmanager.ts`
- `frontend/bindings/app/core/models.ts`
- `frontend/src/i18n/locales/en.json`

Protocol and build:
- `proto/CreateMediaItems.proto`
- `scripts/build-windows.ps1`
- `scripts/build-windows.cmd`

## 4. Blocchi e rischi

- Google Photos performs the final stacking. The app sends the batch and metadata; it cannot force a server-side stack.
- The RAW reconcile type is unverified. If it is rejected, disable "Update Existing Photos to RAW + JPEG".
- The Windows installer depends on the GitHub Actions Release workflow or a native Windows build. The local cross-build OOM'd.
- The Lumen fork is a standalone mirror, not a GitHub-marked fork.
- The gotohp working tree still has the user's build deletions. Committing them would break `version.go` and Wails packaging unless version metadata is moved first.
- GitHub reports dependabot vulnerabilities on `matteolomba/lumen`; they were not addressed in this session.

## 5. Prossima azione

From Windows:

1. Install prerequisites: Rust MSVC toolchain (>= 1.90), Node 24, `protoc`, Visual C++ Build Tools, WebView2.
2. Clone and run:
   ```powershell
   git clone https://github.com/matteolomba/lumen.git
   cd lumen
   powershell -ExecutionPolicy Bypass -File .\scripts\build-windows.ps1
   ```
3. Install `dist\lumen_2.1.1_windows_x64-setup.exe`.
4. Test a fresh `.NEF` + `.JPG` pair with the same stem in one folder.
5. If Google Photos still shows them separately, collect the exact commit error/reason and check whether "Stack similar photos" is enabled in Google Photos settings.

If the build script fails, keep the full failing step and output. `-SkipFrontend` and `-SkipTests` are available to shorten iterations.

## Suggested skills

- `reference-docs` for Rust/Tauri/Google Photos API details.
- `browser-testing` if the Lumen UI is changed.
- `revisione` before merging further work.
- `handoff` to continue the session on another machine.

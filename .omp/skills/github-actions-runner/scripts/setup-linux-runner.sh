#!/usr/bin/env bash
# Register a GitHub Actions self-hosted runner for a repository on Linux/WSL.
# Usage: ./setup-linux-runner.sh [owner/repo] [runner-name]
# Token: https://github.com/<owner>/<repo>/settings/actions/runners/new
set -euo pipefail

REPO="${1:-matteolomba/lumen}"
NAME="${2:-$(hostname)-wsl-$(basename "$REPO")}"
ROOT="${RUNNER_ROOT:-$HOME/actions-runner-$(basename "$REPO")}"

usage() { sed -n '2,4p' "$0" | sed 's/^# //'; }

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

for cmd in curl tar; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "Missing required command: $cmd" >&2; exit 1; }
done

if [[ -f "$ROOT/.runner" ]]; then
  echo "A runner is already configured in $ROOT:"
  sed -n 's/.*"agentName": "\([^"]*\)".*/  name: \1/p; s/.*"gitHubUrl": "\([^"]*\)".*/  repo: \1/p' "$ROOT/.runner"
  echo "Remove it first: cd $ROOT && ./config.sh remove --token <REMOVE_TOKEN>"
  exit 1
fi

mkdir -p "$ROOT"
if [[ ! -x "$ROOT/config.sh" ]]; then
  TARBALL="$(ls "$HOME"/actions-runner/actions-runner-linux-x64-*.tar.gz 2>/dev/null | head -1 || true)"
  if [[ -z "$TARBALL" ]]; then
    echo "Resolving latest runner release..."
    URL="$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest \
      | grep -o 'https://[^"]*actions-runner-linux-x64-[0-9.]*\.tar\.gz' | head -1)"
    [[ -n "$URL" ]] || { echo "Could not resolve the runner download URL" >&2; exit 1; }
    TARBALL="$ROOT/$(basename "$URL")"
    curl -fL "$URL" -o "$TARBALL"
  fi
  echo "Extracting $(basename "$TARBALL") into $ROOT"
  tar xzf "$TARBALL" -C "$ROOT"
fi

if [[ -n "${GITHUB_RUNNER_TOKEN:-}" ]]; then
  TOKEN="$GITHUB_RUNNER_TOKEN"
else
  read -r -s -p "Registration token for $REPO: " TOKEN
  echo
fi
[[ -n "${TOKEN:-}" ]] || { echo "Empty registration token" >&2; exit 1; }

cd "$ROOT"
./config.sh --url "https://github.com/$REPO" --token "$TOKEN" \
  --name "$NAME" --work _work --unattended

if sudo -n true 2>/dev/null; then
  sudo ./svc.sh install "$USER"
  sudo ./svc.sh start
  sudo ./svc.sh status || true
else
  cat <<EOF
Runner configured in $ROOT. Start it with one of:
  cd $ROOT && ./run.sh
  cd $ROOT && sudo ./svc.sh install $USER && sudo ./svc.sh start   # service (asks password)
EOF
fi

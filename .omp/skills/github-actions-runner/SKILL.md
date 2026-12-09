---
name: github-actions-runner
description: Set up, register, and troubleshoot GitHub Actions self-hosted runners (Linux/WSL and Windows) for a repository, including labels, systemd service management, and security rules.
---

# GitHub Actions Self-Hosted Runner

Install and manage self-hosted runners for a repository on this machine.

## When to Use

- The user wants a self-hosted runner for a repo (Linux/WSL or Windows).
- A workflow stays queued: check that a runner with matching labels is online.
- The runner service needs to be inspected, restarted or removed.

## Registration Token

The token is short-lived and comes from the repo's runner page (admin required):

`https://github.com/<owner>/<repo>/settings/actions/runners/new`

Only the user can generate it (or a PAT with admin rights via `--pat`).

## Linux / WSL

Run the bundled script from WSL (Ubuntu here), from this skill's directory
(the directory containing this `SKILL.md`):

```bash
bash scripts/setup-linux-runner.sh matteolomba/lumen
```

The script reuses an existing `actions-runner-linux-x64-*.tar.gz` when present,
prompts for the registration token (hidden input), configures the runner in
`~/actions-runner-<repo>` and installs it as a systemd service when passwordless
sudo is available. Otherwise it prints the foreground/service commands.

Manual equivalent:

```bash
mkdir -p ~/actions-runner-<repo> && cd ~/actions-runner-<repo>
tar xzf ~/actions-runner/actions-runner-linux-x64-<ver>.tar.gz
./config.sh --url https://github.com/<owner>/<repo> --token <TOKEN> \
  --name <host>-wsl-<repo> --work _work --unattended
sudo ./svc.sh install $USER && sudo ./svc.sh start
```

## Windows

Prerequisites: PowerShell 7 (`pwsh`, used by the workflow), Rust MSVC
toolchain, Node 24, `protoc` (`winget install Google.Protobuf`), WebView2.

```powershell
mkdir C:\actions-runner-<repo>; cd C:\actions-runner-<repo>
Invoke-WebRequest -Uri https://github.com/actions/runner/releases/download/v<ver>/actions-runner-win-x64-<ver>.zip -OutFile runner.zip
Expand-Archive runner.zip -DestinationPath .
.\config.cmd --url https://github.com/<owner>/<repo> --token <TOKEN> `
  --name <host>-win-<repo> --work _work --unattended
.\run.cmd
```

There is no `svc.cmd` on Windows. The service is configured during
registration (in an elevated terminal) with `--runasservice`:

```powershell
.\config.cmd --url https://github.com/<owner>/<repo> --token <TOKEN> `
  --name <host>-win-<repo> --work _work --runasservice `
  --windowslogonaccount "$env:USERNAME"
```

- The default service account is `NetworkService`; it does not see your user
  PATH (`cargo`, `node`, `pwsh`), so pass `--windowslogonaccount` for a build
  runner (a password prompt follows) or install the tools machine-wide.
- An already-configured runner refuses to reconfigure: run
  `.\config.cmd remove --token <REMOVE_TOKEN>` first, then reconfigure.
- `run.cmd` as your user is the simplest alternative to the service.

Use the Windows x64 runner for `[self-hosted, windows, x64]` jobs. Do not use
the ARM64 runner unless the machine is ARM64.

## Labels

Standard labels are assigned automatically: `self-hosted`, `linux` or
`windows`, `x64`. Workflows should target those, e.g.:

```yaml
runs-on: [self-hosted, linux, x64]
```

## Security

Never route `pull_request` workflows from a public repo to a self-hosted
runner: the PR code would execute on this machine. Keep self-hosted runners
behind `workflow_dispatch`, tags or trusted branches only.

## Troubleshooting

```bash
systemctl list-units --all | grep actions.runner       # Linux service state
tail -f ~/actions-runner-<repo>/_diag/Runner_*.log      # logs
grep "Listening for Jobs" ~/actions-runner-<repo>/_diag/Runner_*.log
```

`Listening for Jobs` means the runner is connected to GitHub. A queued job
usually means a label mismatch or the runner assigned to another repository.

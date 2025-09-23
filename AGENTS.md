# Repository Guidelines

## Project Structure & Module Organization
This repository orchestrates automated video downloads via `yt-dlp`. Use the `bin/` directory for executable scripts—`bin/ytdlp-watcher.sh` is the primary entry point and expects a populated channel list. Sample configuration lives in `config/channels.list.sample`; copy it to `config/channels.list` and adjust paths or URLs as needed. Systemd unit files belong in `systemd/` when you want to run the watcher as a service. Downloaded media, archives, and logs are created under the directory referenced by `$BASE_ROOT`, with state captured in `.downloaded.txt` and `ytdlp.log`.

## Build, Test, and Development Commands
- `bash bin/ytdlp-watcher.sh`: run the watcher with the default environment configuration.
- `CHANNELS_FILE=config/channels.list.sample BASE_ROOT=/tmp/ytdlp-test bash bin/ytdlp-watcher.sh`: exercise the script locally with disposable paths.
- `shellcheck bin/ytdlp-watcher.sh`: lint the Bash script for common issues before proposing changes.

## Coding Style & Naming Conventions
Author Bash code using `#!/usr/bin/env bash`, `set -euo pipefail`, and two-space indentation. Prefer descriptive `snake_case` for variables and reserve upper-case identifiers for exported configuration such as `CHANNELS_FILE` or `BASE_ROOT`. Keep functions focused, use guard clauses for input validation, and append concise comments only when behaviour is non-obvious. When adding new flags, extend the arrays in `download_latest()` so quoting stays robust.

## Testing Guidelines
There is no automated test suite; rely on targeted smoke runs. Start with the sample channels list, verify logs in `$BASE_ROOT/<platform>/<name>/ytdlp.log`, and confirm that new media files land in the expected tree. When modifying filtering logic, test with both live and upcoming streams to ensure the `FILTER_NOT_UPCOMING_EXPR` guard behaves as expected.

## Commit & Pull Request Guidelines
Write commits that follow the Conventional Commits specification (e.g., `feat:`, `fix:`, `docs:`) and keep each change focused on one concern. Use the subject line to describe the impact, then add a brief body explaining why the change matters when it is not obvious. Pull requests should outline the motivation, summarize manual test steps, and call out required environment variables or secrets. Include sample log excerpts or directory listings when they help reviewers verify behaviour.

## Security & Configuration Tips
Store personal channel lists in the ignored `config/channels.list` file and avoid committing credentials or API tokens. When running on shared hosts, restrict permissions on `$BASE_ROOT` so media and logs stay private, and rotate the lock directory (`$LOCK_DIR`) if you run multiple watchers on the same machine.

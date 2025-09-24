# ytdlp-watcher

Automates recurring `yt-dlp` runs for a curated list of channels. The watcher reads a semicolon-separated configuration file, resolves a target platform, and downloads the newest video for each entry while keeping per-channel archives and logs tidy.

## Features
- Polls each configured channel and grabs only the latest upload or stream.
- Persists state in `.downloaded.txt` archives to avoid duplicate downloads.
- Captures execution details in per-channel `ytdlp.log` files.
- Works with mixed platforms (YouTube, Vimeo, Twitch, etc.) detected from each URL.
- Guards against concurrent executions via a lock directory so multiple runs do not clash.

## Prerequisites
- Bash 4+
- `yt-dlp`
- `ffmpeg`

Install `yt-dlp` and `ffmpeg` with your package manager (e.g. `sudo apt install yt-dlp ffmpeg`) before running the watcher.

## Quick Start
1. Copy the sample channel list and edit it to suit your subscriptions:
   ```bash
   cp config/channels.list.sample config/channels.list
   ```
2. Update `config/channels.list` with one channel per line. See [Channel List Format](#channel-list-format) for details.
3. Run the watcher with a disposable workspace to verify your setup. Use your copy of the channel list and point `BASE_ROOT` at a scratch directory:
   ```bash
   CHANNELS_FILE=config/channels.list BASE_ROOT="$HOME/tmp/ytdlp-test" bash bin/ytdlp-watcher.sh
   ```
4. Review the generated directories under `$BASE_ROOT`, check `ytdlp.log`, and confirm videos downloaded successfully.
5. When satisfied, point `BASE_ROOT` to the real storage location (for example `BASE_ROOT=$HOME/Videos/ytdlp`) and run the script regularly (manually, via cron, or with systemd).

## Channel List Format
Each non-comment line in `config/channels.list` must use semicolons (`;`) as separators. Two layouts are accepted:

- `Name;URL` – the platform is auto-detected from the URL domain.
- `Platform;Name;URL` – supply the platform explicitly (useful for unknown hosts).

Examples:
```
Kurzgesagt;https://www.youtube.com/@kurzgesagt
youtube;My Favourite Streamer;https://www.youtube.com/channel/UC123...
```
Blank lines and lines starting with `#` are ignored.

## Output Layout
Downloads are grouped under `$BASE_ROOT/<platform>/<channel>/`. For each channel the watcher maintains:
- media files named with the configured template (defaults to `%(upload_date>%Y-%m-%d)s - %(title).120s [%(id)s].%(ext)s`)
- `.downloaded.txt` containing the `yt-dlp` archive of processed video IDs
- `ytdlp.log` with timestamped runs and command output

## Configuration Reference
Adjust behaviour through environment variables when launching `bin/ytdlp-watcher.sh`:

| Variable | Default | Purpose |
| --- | --- | --- |
| `CHANNELS_FILE` | `$HOME/.config/ytdlp/channels.list` | Path to the channel list file. |
| `BASE_ROOT` | `/mnt/c/Users/e.zemb/Videos` | Root directory for downloads, archives, and logs. Override this to the directory where you want media stored. |
| `FORMAT` | `bestvideo[ext=mp4]+bestaudio[ext=m4a]/best` | Requested media format passed to `yt-dlp`. |
| `TEMPLATE` | `%(upload_date>%Y-%m-%d)s - %(title).120s [%(id)s].%(ext)s` | Output file naming template. |
| `SUBS` | `--write-subs --sub-langs all,-auto --embed-subs` | Subtitle handling options. Set to empty to disable. |
| `THUMBS` | `--write-thumbnail --convert-thumbnails jpg --embed-thumbnail` | Thumbnail handling options. Set to empty to disable. |
| `META` | `--embed-metadata` | Metadata embedding flags. Set to empty to disable. |
| `ONLY_LATEST_OPTS` | `--playlist-items 1` | Ensures only the latest entry per channel downloads. |
| `YTDLP_EXTRA` | `--concurrent-fragments 5 --sleep-interval 1 --max-sleep-interval 3` | Additional `yt-dlp` tweaks for performance and throttling. |
| `LOCK_DIR` | `/tmp/ytdlp-watch-latest.lock` | Directory used to prevent concurrent runs. |
| `FILTER_NOT_UPCOMING_EXPR` | `live_status != "is_upcoming"` | Skip upcoming streams. Override with caution. |

Unset or set any variable to an empty string (`VARIABLE=""`) to disable that behaviour for a specific run.

## Running with systemd
Sample unit files live under `systemd/`. Update the `ExecStart`, `WorkingDirectory`, and defaults to match where you install the watcher, then copy them into `/etc/systemd/system/` (or `~/.config/systemd/user/`):
```bash
sudo cp systemd/ytdlp-watcher.service /etc/systemd/system/
sudo cp systemd/ytdlp-watcher.timer /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now ytdlp-watcher.timer
```
Copy `config/example.env` to where the service can read it (e.g. `/etc/ytdlp-watcher.env`) and adjust to your environment so the service picks up credentials without editing the unit file:
```bash
sudo cp config/example.env /etc/ytdlp-watcher.env
sudo $EDITOR /etc/ytdlp-watcher.env
```

These examples assume a system-wide installation; adapt paths and permissions for user units as needed. To set custom paths or change the working directory, create a drop-in override:
```bash
sudo mkdir -p /etc/systemd/system/ytdlp-watcher.service.d
printf "[Service]\nWorkingDirectory=/srv/ytdlp-watcher\nEnvironment=BASE_ROOT=/srv/media/ytdlp\nEnvironment=CHANNELS_FILE=/srv/ytdlp-watcher/config/channels.list\n" | sudo tee /etc/systemd/system/ytdlp-watcher.service.d/override.conf
sudo systemctl daemon-reload
sudo systemctl enable --now ytdlp-watcher.timer
```

## Log Rotation
Each channel writes to its own `ytdlp.log`. Use `logrotate` (or a similar tool) to keep logs manageable. Example configuration for `/etc/logrotate.d/ytdlp-watcher`:
```
/srv/media/ytdlp/*/*/ytdlp.log {
  daily
  rotate 14
  compress
  missingok
  notifempty
  copytruncate
}
```
Adjust the glob to match your `BASE_ROOT`, increase `rotate` if you need to retain more history, and add a `su user group` directive if the watcher runs as a non-root user.

## Smoke Test
Execute `bin/smoke-test.sh` to run a dry-run against a single video:
```bash
bash bin/smoke-test.sh
```
The script creates a temporary workspace, disables subtitles/thumbnails, and supplies `--simulate --skip-download` so no files are written. Set `KEEP_SMOKE_ARTIFACTS=1` if you want to inspect the generated `ytdlp.log` after the run.

## Development Tips
- Run `shellcheck bin/ytdlp-watcher.sh` before committing changes to keep the script linted.
- Test with the sample configuration and a disposable `BASE_ROOT` to avoid polluting your main media library.
- Review `ytdlp.log` after each run for errors or rate-limit warnings.

## Contributing
Contributions are welcome! Please open an issue or draft pull request describing the change you have in mind.
- Follow the existing Bash style (`set -euo pipefail`, two-space indentation, descriptive variable names).
- Use Conventional Commits (`feat:`, `fix:`, `docs:`, etc.) for commit messages.
- Run `shellcheck bin/ytdlp-watcher.sh` and smoke-test the watcher with the sample configuration before submitting.

## License
This project is licensed under the [MIT License](LICENSE).

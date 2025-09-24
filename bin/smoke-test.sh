#!/usr/bin/env bash
set -euo pipefail

# Simple dry-run that exercises the watcher end-to-end against a single video.
# Requires network access so yt-dlp can fetch metadata, but skips actual media downloads.

CHANNELS_FILE_TMP="$(mktemp)"
BASE_ROOT_TMP="$(mktemp -d)"

cleanup() {
  if [[ "${KEEP_SMOKE_ARTIFACTS:-0}" == "1" ]]; then
    echo "Preserved smoke test artifacts under: $BASE_ROOT_TMP"
    echo "Temporary channels file: $CHANNELS_FILE_TMP"
  else
    rm -rf "$BASE_ROOT_TMP" "$CHANNELS_FILE_TMP"
  fi
}
trap cleanup EXIT

cat >"$CHANNELS_FILE_TMP" <<'CHANNELS'
Smoke Test Video;https://www.youtube.com/watch?v=dQw4w9WgXcQ
CHANNELS

echo "Running ytdlp-watcher smoke test..."
echo "Workspace: $BASE_ROOT_TMP"
echo "Channels file: $CHANNELS_FILE_TMP"
echo

SUBS="" \
THUMBS="" \
META="" \
YTDLP_EXTRA="--simulate --skip-download" \
BASE_ROOT="$BASE_ROOT_TMP" \
CHANNELS_FILE="$CHANNELS_FILE_TMP" \
ONLY_LATEST_OPTS="--playlist-items 1" \
  bash "$(dirname "$0")/ytdlp-watcher.sh"

echo
log_dir="$BASE_ROOT_TMP/youtube/Smoke_Test_Video"
log_file="$log_dir/ytdlp.log"
if [[ -f "$log_file" ]]; then
  echo "Watcher log snippet ($log_file):"
  tail -n 20 "$log_file"
else
  echo "Expected log file not found at: $log_file"
fi

echo "Smoke test completed."
if [[ "${KEEP_SMOKE_ARTIFACTS:-0}" != "1" ]]; then
  echo "Artifacts were cleaned up; set KEEP_SMOKE_ARTIFACTS=1 to keep them."
fi

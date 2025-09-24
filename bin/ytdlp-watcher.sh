#!/usr/bin/env bash
set -euo pipefail

# === Paramètres globaux ===
CHANNELS_FILE="${CHANNELS_FILE:-$HOME/.config/ytdlp/channels.list}"
BASE_ROOT="${BASE_ROOT:-/mnt/c/Users/e.zemb/Videos}"   # arbo: <BASE_ROOT>/<plateforme>/<nom>
FORMAT="${FORMAT:-bestvideo[ext=mp4]+bestaudio[ext=m4a]/best}"
TEMPLATE="${TEMPLATE:-%(upload_date>%Y-%m-%d)s - %(title).120s [%(id)s].%(ext)s}"

# Sous-titres / miniatures / métadonnées (mets "" pour désactiver)
SUBS="${SUBS:---write-subs --sub-langs all,-auto --embed-subs}"
THUMBS="${THUMBS:---write-thumbnail --convert-thumbnails jpg --embed-thumbnail}"
META="${META:---embed-metadata}"

# Options utiles yt-dlp
YTDLP_EXTRA="${YTDLP_EXTRA:---concurrent-fragments 5 --sleep-interval 1 --max-sleep-interval 3}"
ONLY_LATEST_OPTS="${ONLY_LATEST_OPTS:---playlist-items 1}"
FILTER_NOT_UPCOMING_EXPR='live_status != "is_upcoming"'

# Verrou anti-exécutions concurrentes
LOCK_DIR="${LOCK_DIR:-/tmp/ytdlp-watch-latest.lock}"
trap 'rm -rf "$LOCK_DIR"' EXIT
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
  echo "Un autre run est en cours (lock: $LOCK_DIR)."
  exit 0
fi

command -v yt-dlp >/dev/null || { echo "yt-dlp introuvable."; exit 1; }
command -v ffmpeg  >/dev/null || { echo "ffmpeg introuvable."; exit 1; }
[[ -f "$CHANNELS_FILE" ]] || { echo "Fichier des chaînes introuvable: $CHANNELS_FILE"; exit 1; }

detect_platform() {
  local url="$1"
  local host="${url#*://}"; host="${host%%/*}"
  host="${host#www.}"; host="${host,,}"
  case "$host" in
    youtube.com|m.youtube.com|music.youtube.com|youtu.be) echo "youtube" ;;
    vimeo.com|player.vimeo.com)                           echo "vimeo" ;;
    dailymotion.com)                                      echo "dailymotion" ;;
    tiktok.com)                                           echo "tiktok" ;;
    soundcloud.com)                                       echo "soundcloud" ;;
    twitch.tv)                                            echo "twitch" ;;
    facebook.com|fb.watch)                                echo "facebook" ;;
    twitter.com|x.com)                                    echo "twitter" ;;
    instagram.com)                                        echo "instagram" ;;
    *) echo "other" ;;
  esac
}

sanitize_name() {
  local s="$1"
  s="${s//[^[:alnum:][:space:]\-_]/_}"
  s="${s// /_}"
  printf "%s" "$s"
}

overall_rc=0

download_latest() {
  local platform="$1"
  local name="$2"
  local url="$3"

  local safe_platform; safe_platform="$(sanitize_name "$platform")"
  local safe_name;     safe_name="$(sanitize_name "$name")"

  local base_dir="$BASE_ROOT/$safe_platform/$safe_name"
  local archive_file="$base_dir/.downloaded.txt"
  local log_file="$base_dir/ytdlp.log"

  mkdir -p "$base_dir"

  # Construire la ligne de commande avec des tableaux (évite les soucis de quoting)
  local -a cmd=( yt-dlp
    --ignore-errors
    --no-overwrites
    --continue
    --download-archive "$archive_file"
    --output "$TEMPLATE"
    --paths "$base_dir"
    --format "$FORMAT"
    --merge-output-format mp4
    --match-filter "$FILTER_NOT_UPCOMING_EXPR"
  )

  if [[ -n "$SUBS" ]]; then
    local -a subs_args
    read -r -a subs_args <<< "$SUBS"
    cmd+=( "${subs_args[@]}" )
  fi

  if [[ -n "$THUMBS" ]]; then
    local -a thumb_args
    read -r -a thumb_args <<< "$THUMBS"
    cmd+=( "${thumb_args[@]}" )
  fi

  if [[ -n "$META" ]]; then
    local -a meta_args
    read -r -a meta_args <<< "$META"
    cmd+=( "${meta_args[@]}" )
  fi

  if [[ -n "$ONLY_LATEST_OPTS" ]]; then
    local -a latest_args
    read -r -a latest_args <<< "$ONLY_LATEST_OPTS"
    cmd+=( "${latest_args[@]}" )
  fi

  if [[ -n "$YTDLP_EXTRA" ]]; then
    local -a extra_args
    read -r -a extra_args <<< "$YTDLP_EXTRA"
    cmd+=( "${extra_args[@]}" )
  fi
  cmd+=( "$url" )

  {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] === $platform / $name ==="
    echo "URL: $url"
    echo "+ ${cmd[*]}"
  } >>"$log_file"

  # --- Ne pas laisser 'set -e' casser la boucle : capturer le code de retour ---
  set +e
  "${cmd[@]}" >>"$log_file" 2>&1
  rc=$?
  set -e

  # Quelques codes non fatals possibles : traite-les comme « on continue »
  # 0: OK ; 1/2: erreurs génériques/téléchargement ; d’autres codes existent selon les cas.
  if [[ $rc -eq 0 ]]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] SUCCÈS $platform / $name (rc=$rc)" >>"$log_file"
    return 0
  else
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ÉCHEC  $platform / $name (rc=$rc) — je continue avec la suivante" >>"$log_file"
    overall_rc=1
    return 0  # on CONTINUE la boucle
  fi
}

# Lecture des lignes (Nom;URL) ou (Plateforme;Nom;URL)
while IFS= read -r raw; do
  [[ -z "${raw// }" ]] && continue
  [[ "$raw" =~ ^[[:space:]]*# ]] && continue

  IFS=';' read -r f1 f2 f3 <<< "$raw"
  if [[ -n "${f3:-}" ]]; then
    platform="$f1"; name="$f2"; url="$f3"
  else
    platform=""; name="$f1"; url="$f2"
  fi

  if [[ -z "${name:-}" || -z "${url:-}" ]]; then
    echo "Ligne invalide (attendu: Nom;URL ou Plateforme;Nom;URL) -> $raw"
    overall_rc=1
    continue
  fi

  [[ -z "$platform" ]] && platform="$(detect_platform "$url")"
  download_latest "$platform" "$name" "$url"

done < "$CHANNELS_FILE"

exit $overall_rc

#!/usr/bin/env bash
# yt-mp3-with-txt-subs-pipx.sh
# Download MP3 + subtitles (keep .srt), convert .srt → .txt.
# Strategy: try audio-only first; on failure -> download full video then ffmpeg → MP3.
#
# Usage:
#   BROWSER=chrome ./yt-mp3-with-txt-subs-pipx.sh urls.txt /path/to/out "en.*" [--no-srt]
#   BROWSER=safari ./yt-mp3-with-txt-subs-pipx.sh urls.txt ~/Downloads "all"
#
# Env toggles:
#   YTDLP=/custom/path/yt-dlp      # optional override
#   STRATEGY=audio-first|video-first   (default: audio-first)
#   KEEP_VIDEO=1                       (keep original video after MP3)
#   IPV=4|6                            (default: 4) force IPv4/IPv6

set -euo pipefail

# --- Locate yt-dlp (prefer pipx install) ---
if [[ -n "${YTDLP:-}" ]]; then
  YTDLP_BIN="$YTDLP"
elif [[ -x "$HOME/.local/bin/yt-dlp" ]]; then
  YTDLP_BIN="$HOME/.local/bin/yt-dlp"
else
  YTDLP_BIN="$(command -v yt-dlp || true)"
fi

need() { command -v "$1" >/dev/null 2>&1 || { echo "ERROR: '$1' not found." >&2; exit 1; }; }
[[ -n "${YTDLP_BIN:-}" ]] || { echo "ERROR: yt-dlp not found. Run setup-yt-dlp-pipx.sh first." >&2; exit 1; }
need "$YTDLP_BIN"
need ffmpeg

# --- Inputs ---
URL_FILE="${1:-}"
OUT_DIR="${2:-}"
SUB_LANGS="${3:-en.*}"   # e.g. "en.*", "fr,es,en", "all"
DELETE_SRT_FLAG="${4:-}" # --no-srt to delete SRT after creating TXT

if [[ -z "$URL_FILE" || -z "$OUT_DIR" ]]; then
  echo "Usage: $0 <url_file.txt> <output_dir> [sub_langs] [--no-srt]" >&2
  exit 1
fi
[[ -f "$URL_FILE" ]] || { echo "ERROR: URL file '$URL_FILE' not found." >&2; exit 1; }
mkdir -p "$OUT_DIR"

# --- Options / env toggles ---
BROWSER="${BROWSER:-}"   # chrome | safari | "" (none)
STRATEGY="${STRATEGY:-audio-first}"
KEEP_VIDEO="${KEEP_VIDEO:-0}"
IPV="${IPV:-4}"

cookies_flag=()
if [[ -n "$BROWSER" ]]; then
  cookies_flag=(--cookies-from-browser "$BROWSER")
fi

force_ip=()
if [[ "$IPV" == "6" ]]; then
  force_ip=(--force-ipv6)
else
  force_ip=(--force-ipv4)
fi

# Common yt-dlp opts
COMMON_BASE_OPTS=(
  --continue
  --retries 10
  --fragment-retries 10
  --concurrent-fragments 1
  --trim-filenames 240
  --embed-metadata
  --write-subs --write-auto-subs --sub-langs "$SUB_LANGS" --convert-subs srt
  --extractor-args "youtube:player_client=web"
  "${force_ip[@]}"
)

# Try audio-only first (Opus/M4A, then ffmpeg converts to MP3)
AUDIO_OPTS=(
  -x --audio-format mp3 --audio-quality 0
  -f "bestaudio/best"
)

# Fallback: full video (best muxed or best video+audio), then extract MP3
VIDEO_OPTS=(
  -f "bv*+ba/best"
)

trim() { sed 's/^[[:space:]]*//;s/[[:space:]]*$//' ; }

safe_ffmpeg_to_mp3() {
  local in="$1"; local out="$2"
  ffmpeg -nostdin -y -i "$in" -vn -acodec libmp3lame -q:a 0 -map_metadata 0 -id3v2_version 3 "$out"
}

convert_srts_to_txt() {
  find "$OUT_DIR" -type f -name "*.srt" -print0 | while IFS= read -r -d '' srt; do
    local txt="${srt%.srt}.txt"
    if [[ -f "$txt" && "$txt" -nt "$srt" ]]; then continue; fi
    awk '
      /^[[:space:]]*$/ { blank=1; next }
      /^[0-9]+[[:space:]]*$/ { next }
      /-->/ { next }
      { if (blank) { print ""; blank=0 } print }
    ' "$srt" > "$txt"
  done

  if [[ "$DELETE_SRT_FLAG" == "--no-srt" ]]; then
    find "$OUT_DIR" -type f -name "*.srt" -delete
  fi
}

download_audio_first() {
  local url="$1" tpl="$2"
  if "$YTDLP_BIN" \
      "${COMMON_BASE_OPTS[@]}" "${AUDIO_OPTS[@]}" "${cookies_flag[@]}" \
      --output "$tpl" --paths "$OUT_DIR" "$url"; then
    return 0
  fi
  return 1
}

download_video_then_extract() {
  local url="$1" tpl="$2"
  "$YTDLP_BIN" \
    "${COMMON_BASE_OPTS[@]}" "${VIDEO_OPTS[@]}" "${cookies_flag[@]}" \
    --output "$tpl" --paths "$OUT_DIR" "$url"

  # Convert downloaded media to MP3 (mp4/webm/mkv/m4a)
  find "$OUT_DIR" -type f \( -iname "*.mp4" -o -iname "*.webm" -o -iname "*.mkv" -o -iname "*.m4a" \) -print0 \
  | while IFS= read -r -d '' media; do
      mp3="${media%.*}.mp3"
      [[ -f "$mp3" && "$mp3" -nt "$media" ]] && continue
      echo "Extracting MP3: $(basename "$media") -> $(basename "$mp3")"
      safe_ffmpeg_to_mp3 "$media" "$mp3"
      if [[ "$KEEP_VIDEO" != "1" ]]; then rm -f -- "$media"; fi
    done
}

process_url() {
  local url="$1"
  echo "=== Inspecting: $url ==="
  local count
  count=$("$YTDLP_BIN" --flat-playlist --print "%(id)s" "$url" 2>/dev/null | wc -l | awk '{print $1}')
  if [[ "$count" -gt 1 ]]; then
    echo "Detected PLAYLIST with $count entries. Downloading…"
    local tpl="$OUT_DIR/%(playlist_title,playlist_id)s/%(playlist_index)03d - %(title)s.%(ext)s"
    if [[ "$STRATEGY" == "video-first" ]]; then
      download_video_then_extract "$url" "$tpl"
    else
      if ! download_audio_first "$url" "$tpl"; then
        echo "Audio-only failed; falling back to full video → MP3…"
        download_video_then_extract "$url" "$tpl"
      fi
    fi
  else
    echo "Detected SINGLE VIDEO. Downloading…"
    local tpl="$OUT_DIR/%(title)s/%(title)s.%(ext)s"
    if [[ "$STRATEGY" == "video-first" ]]; then
      download_video_then_extract "$url" "$tpl"
    else
      if ! download_audio_first "$url" "$tpl"; then
        echo "Audio-only failed; falling back to full video → MP3…"
        download_video_then_extract "$url" "$tpl"
      fi
    fi
  fi
}

# Main loop
while IFS= read -r RAW || [[ -n "${RAW:-}" ]]; do
  URL="$(printf '%s' "${RAW:-}" | trim)"
  [[ -z "$URL" || "$URL" =~ ^# ]] && continue
  process_url "$URL"
  convert_srts_to_txt
  echo "=== Done: $URL ==="; echo
done < "$URL_FILE"

echo "All done. Files under: $OUT_DIR"
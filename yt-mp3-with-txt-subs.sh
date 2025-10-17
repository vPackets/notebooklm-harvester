#!/usr/bin/env bash
# yt-dlp-for-notebooklm.sh
# Download best audio (MP3) + subtitles as TXT **and keep original .srt**
# Works for both single videos and playlists listed in a text file.
#
# Usage:
#   ./yt-dlp-for-notebooklm.sh urls.txt /path/to/output [SUB_LANGS] [--no-srt]
# Examples:
#   ./yt-dlp-for-notebooklm.sh urls.txt ~/Downloads "en.*"
#   ./yt-dlp-for-notebooklm.sh urls.txt ~/yt-dl all --no-srt
#
# Notes:
# - Requires: yt-dlp, ffmpeg
# - Expands playlists automatically; single videos stay single.
# - Subs: tries publisher subs first, then auto-subs; converts to .srt, then to .txt.
# - DEFAULT: keep the original .srt files. Pass --no-srt to delete them after creating .txt.

set -euo pipefail

need() { command -v "$1" >/dev/null 2>&1 || { echo "ERROR: '$1' not found." >&2; exit 1; }; }
need yt-dlp
need ffmpeg

URL_FILE="${1:-}"
OUT_DIR="${2:-}"
SUB_LANGS="${3:-en.*}"     # e.g. "en.*", "fr,es,en", or "all"
DELETE_SRT_FLAG="${4:-}"   # pass --no-srt to delete .srt (default: keep)

if [[ -z "$URL_FILE" || -z "$OUT_DIR" ]]; then
  echo "Usage: $0 <url_file.txt> <output_dir> [sub_langs] [--no-srt]" >&2
  exit 1
fi
[[ -f "$URL_FILE" ]] || { echo "ERROR: URL file '$URL_FILE' not found." >&2; exit 1; }

mkdir -p "$OUT_DIR"

# Common yt-dlp options (for both videos and playlists)
common_opts=(
  --continue
  --retries 10
  --fragment-retries 10
  --concurrent-fragments 5
  --trim-filenames 240
  --embed-metadata
  --write-subs --write-auto-subs --sub-langs "$SUB_LANGS" --convert-subs srt
  -x --audio-format mp3 --audio-quality 0
)

# Helper: robust trim
trim() { sed 's/^[[:space:]]*//;s/[[:space:]]*$//' ; }

# Process each non-empty, non-comment line
while IFS= read -r RAW || [[ -n "$RAW" ]]; do
  URL="$(printf '%s' "$RAW" | trim)"
  [[ -z "$URL" || "$URL" =~ ^# ]] && continue

  echo "=== Inspecting: $URL ==="
  # Detect if it's a playlist by counting flat entries. (>1 → playlist)
  entry_count=$(yt-dlp --flat-playlist --print "%(id)s" "$URL" 2>/dev/null | wc -l | awk '{print $1}')
  if [[ "$entry_count" -gt 1 ]]; then
    echo "Detected PLAYLIST with $entry_count entries. Downloading all items…"
    yt-dlp \
      "${common_opts[@]}" \
      --yes-playlist \
      --output "$OUT_DIR/%(playlist_title,playlist_id)s/%(playlist_index)03d - %(title)s.%(ext)s" \
      --paths "$OUT_DIR" \
      "$URL"
  else
    echo "Detected SINGLE VIDEO. Downloading…"
    yt-dlp \
      "${common_opts[@]}" \
      --no-playlist \
      --output "$OUT_DIR/%(title)s/%(title)s.%(ext)s" \
      --paths "$OUT_DIR" \
      "$URL"
  fi

  echo "Converting .srt → .txt (strip timestamps)…"
  # Convert every .srt under OUT_DIR touched by this run into .txt.
  # We strip numeric cue indices and lines with "-->" (SRT timestamps).
  # Also drop empty lines at the ends of blocks.
  find "$OUT_DIR" -type f -name "*.srt" -print0 | while IFS= read -r -d '' srt; do
    txt="${srt%.srt}.txt"
    # Skip if txt already exists and is newer
    if [[ -f "$txt" && "$txt" -nt "$srt" ]]; then
      continue
    fi
    echo "  $srt -> $txt"
    awk '
      /^[[:space:]]*$/ { blank=1; next }        # collapse multiple blank lines
      /^[0-9]+[[:space:]]*$/ { next }           # drop numeric cue indices
      /-->/ { next }                            # drop timestamp lines
      { if (blank) { print ""; blank=0 } print }' "$srt" > "$txt"
  done

  # Delete .srt only if user explicitly passes --no-srt
  if [[ "$DELETE_SRT_FLAG" == "--no-srt" ]]; then
    find "$OUT_DIR" -type f -name "*.srt" -delete
  fi

  echo "=== Done: $URL ==="
  echo
done < "$URL_FILE"

echo "All done. Files saved under: $OUT_DIR"

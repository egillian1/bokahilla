#!/bin/bash
# Convert one EPUB to KEPUB and copy to Dropbox.
# Usage: process-book.sh <file> [subfolder]
set -uo pipefail
. /opt/books/config.env

file="$1"
sub="${2:-}"
sub="${sub#/}"      # strip leading slash from "/Eft" -> "Eft"
sub="${sub%/}"      # strip trailing slash, just in case
[[ "$sub" == "." ]] && sub=""
base="$(basename "$file")"
stem="${base%.[eE][pP][uU][bB]}"
echo "[process-book] start: $base -> ${sub:-<root>}"

fail() {
  echo "[process-book] FAILED: $1 ($base)" >&2
  echo "$(date -Is) $1: $base" >> "$BOOKS_ROOT/failed/log"
  mv "$file" "$BOOKS_ROOT/failed/" 2>/dev/null
  exit 1
}

command -v kepubify >/dev/null || fail "kepubify not found in PATH"
[[ "$stem" =~ [\|\":?] ]] && fail "bad filename characters"

# Truncate overlong stems (255-byte filesystem limit; kepubify adds
# suffixes, and the Kobo's own filesystem has the same limit)
stem="${stem:0:100}"

# Delivery target: Apps/Rakuten Kobo[/Eft][/Glitterbug/...]
target="${DROPBOX_REMOTE%/}${sub:+/$sub}"

mkdir -p "$BOOKS_ROOT/processing/out"
cp "$file" "$BOOKS_ROOT/processing/$stem.epub" || fail "could not stage file"
rm -f "$file"

kepubify "$BOOKS_ROOT/processing/$stem.epub" --output "$BOOKS_ROOT/processing/out/" \
  || fail "kepubify conversion error"

# Discover kepubify's actual output (v5 appends "_converted.kepub.epub")
shopt -s nullglob
outputs=("$BOOKS_ROOT"/processing/out/*.kepub.epub)
shopt -u nullglob
[[ ${#outputs[@]} -ge 1 ]] || fail "kepubify produced no output"

existing="$(rclone lsf --files-only "$target" 2>/dev/null || true)"
if grep -qF "$stem" <<<"$existing"; then
  echo "[process-book] already in $target, skipping upload"
  rm -rf "$BOOKS_ROOT/processing/out"
  mv "$BOOKS_ROOT/processing/$stem.epub" "$BOOKS_ROOT/processed/" 2>/dev/null
  exit 0
fi

rclone copy "$BOOKS_ROOT/processing/out" "$target" --include "*.kepub.epub" \
  || fail "rclone upload failed"

rm -rf "$BOOKS_ROOT/processing/out"
echo "$(date -Is) shipped to $target: $(basename "${outputs[0]}")" >> "$BOOKS_ROOT/shipped.log"
echo "[process-book] shipped to $target: $(basename "${outputs[0]}")"
#!/bin/bash
# Watch inbox/ (recursively); process every EPUB that lands there.
. /opt/books/config.env

inotifywait -r -m -e close_write,moved_to --format '%w%f' "$BOOKS_ROOT/inbox" |
while read -r file; do
  case "$file" in
    *.epub|*.EPUB)
      sleep 5   # allow writers (mailpoll, Syncthing) to finish
      rel="${file#"$BOOKS_ROOT/inbox"}"
      sub="$(dirname "$rel")"
      [[ "$sub" == "." ]] && sub=""
      /opt/books/process-book.sh "$file" "$sub" || true
      ;;
  esac
done

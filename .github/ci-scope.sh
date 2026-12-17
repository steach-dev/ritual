#!/usr/bin/env bash
# Reads changed paths on stdin and says what CI has to run. No paths means unknown: run it all.
full=false site=false count=0
while IFS= read -r path; do
  count=$((count + 1))
  case $path in
    site/*) site=true ;;
    doc/* | llms.txt) ;;
    */*) full=true ;; # Markdown under lib/, plugin/ and fixtures/ is loaded or tested.
    *.md) ;;
    *) full=true ;;
  esac
done
[ "$count" -gt 0 ] || full=true site=true
printf 'full=%s\nsite=%s\n' "$full" "$site"

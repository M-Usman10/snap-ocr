#!/bin/bash
# Cmd+Shift+S: capture screen interactively, save to a fixed file, and copy the image to the clipboard.
# The saved file is what the OCR script later reads (clipboard gets overwritten by OCR text).

SHOT="$HOME/snap-ocr/latest.png"
STATUS="$HOME/snap-ocr/status"

printf 'capturing' > "$STATUS"
trap 'printf idle > "$STATUS"' EXIT

# Capture to a temp file first, then atomically move it into place. This guarantees
# the OCR script never reads a half-written PNG (the cause of stale/old-text results).
# NOTE: screencapture refuses dot-prefixed (hidden) filenames, so use a plain name.
TMP="$HOME/snap-ocr/latest_tmp.png"

# Capture a single window: -w shows a camera cursor, click the window you want.
# This grabs only that window (no menu bar, dock, desktop, or other apps) with
# no Accessibility permission and no bounds math. -o drops the window shadow.
/usr/sbin/screencapture -wox "$TMP"

# If the user pressed Esc, no file is written / it's empty — bail quietly.
if [ ! -s "$TMP" ]; then
  rm -f "$TMP"
  exit 0
fi

mv -f "$TMP" "$SHOT"

# Copy the image to the clipboard.
osascript -e 'set the clipboard to (read (POSIX file "'"$SHOT"'") as «class PNGf»)'

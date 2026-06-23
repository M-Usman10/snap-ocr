#!/bin/bash
# Cmd+Shift+O: OCR the last (active-window) screenshot with GLM-OCR, copy text to clipboard.
#
# GLM-OCR needs the "Text Recognition:" prompt and num_ctx >= 16384 for images.
# The image is downscaled to ~960px wide first: well above the ~800px accuracy
# floor we measured, but ~3-4x fewer pixels than the raw capture -> much faster.
# keep_alive keeps the model resident in VRAM so repeat presses skip cold start.

SHOT="$HOME/snap-ocr/latest.png"
MODEL="glm-ocr"
STATUS="$HOME/snap-ocr/status"

printf 'capturing' > "$STATUS"
trap 'printf idle > "$STATUS"' EXIT

# Capture first (independent of Cmd+Shift+S): click the window to OCR.
# -w = pick a window, -o = no shadow, -x = no sound.
# NOTE: screencapture refuses dot-prefixed (hidden) filenames, so use a plain name.
TMP="$HOME/snap-ocr/ocr_tmp.png"
/usr/sbin/screencapture -wox "$TMP"

# Esc / empty capture -> bail quietly.
if [ ! -s "$TMP" ]; then
  rm -f "$TMP"
  exit 0
fi
mv -f "$TMP" "$SHOT"

# screencapture -w unavoidably copies the captured image to the clipboard.
# Clear it now so that if OCR fails, a stale screenshot can't be pasted; the
# OCR text is written to the clipboard at the very end on success.
printf '' | pbcopy

# Now switch the indicator to the OCR phase.
printf 'ocr' > "$STATUS"

# Downscale a copy to 960px wide (only if wider than that).
SMALL="$HOME/snap-ocr/.ocr_small.png"
WIDTH=$(sips -g pixelWidth "$SHOT" 2>/dev/null | awk '/pixelWidth/{print $2}')
if [ -n "$WIDTH" ] && [ "$WIDTH" -gt 960 ]; then
  sips --resampleWidth 960 "$SHOT" --out "$SMALL" >/dev/null 2>&1
else
  cp "$SHOT" "$SMALL"
fi

TEXT="$(python3 - "$SMALL" "$MODEL" <<'PY'
import base64, json, sys, urllib.request

path, model = sys.argv[1], sys.argv[2]
img = base64.b64encode(open(path, "rb").read()).decode()
payload = {
    "model": model,
    "prompt": "Text Recognition:",
    "images": [img],
    "stream": False,
    "think": False,
    "keep_alive": "30m",
    "options": {"temperature": 0, "num_ctx": 16384},
}
req = urllib.request.Request(
    "http://localhost:11434/api/generate",
    data=json.dumps(payload).encode(),
    headers={"Content-Type": "application/json"},
)
try:
    resp = json.load(urllib.request.urlopen(req, timeout=180))
    sys.stdout.write(resp.get("response", "").strip())
except Exception as e:
    sys.stderr.write(str(e))
    sys.exit(1)
PY
)"

if [ -z "$TEXT" ]; then
  osascript -e 'display notification "OCR returned no text." with title "snap-ocr"'
  exit 1
fi

printf '%s' "$TEXT" | pbcopy

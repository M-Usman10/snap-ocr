# snap-ocr

A tiny macOS tool for screenshot capture and on-device OCR using a local Ollama
vision model. Two global hotkeys, an elegant menu bar indicator, everything runs
locally — no cloud, no API keys.

- **⇧⌘S** — click a window to capture; the image is copied to the clipboard.
- **⇧⌘O** — click a window to capture *and* OCR it; the extracted text is copied
  to the clipboard.

The menu bar shows a camera icon at idle, and an animated **Capturing** /
**Reading** indicator while each step runs.

## How it works

- Screenshots use the built-in `screencapture -w` (click-to-pick a single window,
  so no menu bar / dock / desktop clutter ends up in the OCR).
- Before OCR the image is downscaled to ~960px wide. This is comfortably above the
  measured accuracy floor (~800px) but ~3–4× fewer pixels than a Retina capture,
  which makes OCR much faster.
- OCR runs against [GLM-OCR](https://ollama.com/library/glm-ocr) via Ollama's local
  HTTP API. The model is sent the image as base64, with the `Text Recognition:`
  prompt and `num_ctx: 16384` (required for images). `keep_alive: 30m` keeps the
  model warm in VRAM between presses to avoid cold-start latency.

## Requirements

- macOS
- [Ollama](https://ollama.com) with the OCR model pulled:
  ```sh
  ollama pull glm-ocr
  ```
- [skhd](https://github.com/koekeishiya/skhd) for global hotkeys:
  ```sh
  brew install koekeishiya/formulae/skhd
  ```
- Swift toolchain (`swiftc`, included with Xcode Command Line Tools) to build the
  menu bar app.

## Setup

1. Clone this repo to `~/snap-ocr` (the scripts assume that path):
   ```sh
   git clone <repo-url> ~/snap-ocr
   ```

2. Build the menu bar indicator:
   ```sh
   cd ~/snap-ocr
   swiftc -O SSOCRBar.swift -o SSOCRBar
   ```

3. Make the scripts executable:
   ```sh
   chmod +x screenshot.sh ocr.sh
   ```

4. Add the hotkeys to `~/.skhdrc`:
   ```
   cmd + shift - s : ~/snap-ocr/screenshot.sh
   cmd + shift - o : ~/snap-ocr/ocr.sh
   ```
   then start skhd:
   ```sh
   skhd --start-service
   ```

5. Auto-start the menu bar app at login (optional). Copy the included LaunchAgent
   and load it:
   ```sh
   cp com.ssocr.bar.plist ~/Library/LaunchAgents/
   launchctl load ~/Library/LaunchAgents/com.ssocr.bar.plist
   ```

### Permissions

Grant macOS permissions in **System Settings → Privacy & Security**:

- **Screen & System Audio Recording** → add `skhd` (so triggered captures can see
  the screen).
- **Accessibility** → add `skhd` (so it can capture global hotkeys).

## Files

| File | Purpose |
| --- | --- |
| `screenshot.sh` | ⇧⌘S — capture a window to the clipboard. |
| `ocr.sh` | ⇧⌘O — capture a window, OCR it, copy text to the clipboard. |
| `SSOCRBar.swift` | Menu bar status indicator (build with `swiftc`). |
| `com.ssocr.bar.plist` | LaunchAgent to auto-start the menu bar app. |

## Notes

- Tested with `glm-ocr`. `Maternion/LightOnOCR-2:1b` also works as an OCR engine
  if you prefer it — change `MODEL` in `ocr.sh`.
- Both models transcribe everything they see, so capturing a single window (rather
  than the full screen) is what keeps the output clean.

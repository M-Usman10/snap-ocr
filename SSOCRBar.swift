// SSOCRBar — a tiny menu bar indicator for the screenshot/OCR hotkeys.
// It watches ~/snap-ocr/status and updates the menu bar icon + title accordingly.
//
// Status file contents (written by the shell scripts):
//   idle        -> camera icon, no text
//   capturing   -> "Capturing…"
//   ocr         -> "Reading…" (with a spinning brain/text icon feel)
//
// Build:  swiftc -O SSOCRBar.swift -o SSOCRBar
// Run:    ./SSOCRBar   (or via the LaunchAgent installed below)

import Cocoa

let statusPath = (NSHomeDirectory() as NSString).appendingPathComponent("snap-ocr/status")

final class AppDelegate: NSObject, NSApplicationDelegate {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    var timer: Timer?
    var animTimer: Timer?
    var animFrame = 0
    var lastState = ""
    var animPrefix = ""   // current label, e.g. "Reading" — empty when idle

    // Frames used to animate the "working" states.
    let spinnerFrames = ["◐", "◓", "◑", "◒"]

    func applicationDidFinishLaunching(_ notification: Notification) {
        render(state: "idle")
        // Poll the status file a few times per second — cheap and reliable.
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            self?.tick()
        }

        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "snap-ocr", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Cmd+Shift+S — Screenshot", action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Cmd+Shift+O — OCR to clipboard", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    func tick() {
        let state = (try? String(contentsOfFile: statusPath, encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "idle"
        if state != lastState {
            lastState = state
            render(state: state)
        }
    }

    func render(state: String) {
        animTimer?.invalidate()
        animTimer = nil
        guard let button = statusItem.button else { return }

        switch state {
        case "capturing":
            button.image = nil
            startAnimating(prefix: "Capturing")
        case "ocr":
            button.image = nil
            startAnimating(prefix: "Reading")
        default: // idle
            animPrefix = ""
            button.title = ""
            button.image = symbol("camera.viewfinder")
        }
    }

    func startAnimating(prefix: String) {
        animFrame = 0
        animPrefix = prefix
        tickAnim()  // draw first frame immediately
        // A single selector-based repeating timer drives the spinner. Using a
        // method (not a captured closure) avoids ARC releasing the render block,
        // which previously made the label disappear mid-OCR.
        animTimer = Timer.scheduledTimer(timeInterval: 0.25, target: self,
                                         selector: #selector(tickAnim),
                                         userInfo: nil, repeats: true)
    }

    @objc func tickAnim() {
        guard let button = statusItem.button, !animPrefix.isEmpty else { return }
        let f = spinnerFrames[animFrame % spinnerFrames.count]
        button.title = "\(animPrefix) \(f)"
        animFrame += 1
    }

    // Returns a template SF Symbol image that adapts to light/dark menu bars.
    func symbol(_ name: String) -> NSImage? {
        let img = NSImage(systemSymbolName: name, accessibilityDescription: name)
        img?.isTemplate = true
        return img
    }

    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory) // menu bar only, no dock icon
let delegate = AppDelegate()
app.delegate = delegate
app.run()

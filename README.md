<p align="center">
  <img src="assets/hero-banner.png" alt="SnapRec — Drag-to-record screen regions on macOS" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-15%2B-black?style=flat-square&logo=apple" alt="macOS 15+">
  <img src="https://img.shields.io/badge/Swift-Native%20ScreenCaptureKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift ScreenCaptureKit">
  <img src="https://img.shields.io/badge/License-MIT-blue?style=flat-square" alt="MIT License">
</p>

**SnapRec** brings `⌘⇧4`-style **drag-to-record** video capture to macOS. Press one shortcut, drag a box anywhere on your screen, and recording starts **the instant you release the mouse button**—with no toolbar, no dimmed screen, and no extra clicks.

---

## Why SnapRec?

macOS has `⌘⇧4` for instant drag-to-screenshot, but built-in region video recording always forces you through `⌘⇧5` → *Record Selected Portion* → adjust frame → click *Record*.

SnapRec eliminates the extra steps:

1. **Press `⌘⇧6`** — your cursor turns into a crosshair across all displays.
2. **Drag & release** — draw a rectangle with live `W × H` pixel dimensions and release to start recording immediately.
3. **Press `⌘⇧6` again** (or click the red **REC** icon in the menu bar) — stops recording and reveals your `.mp4` / `.mov` / `.gif` in Finder.

<p align="center">
  <img src="assets/workflow-steps.png" alt="How SnapRec works in 3 steps" width="100%">
</p>

## Demo

<p align="center">
  <img src="assets/demo.gif" alt="SnapRec 5-second drag-to-record demo" width="100%">
</p>

> Prefer MP4? Download [`demo.mp4`](https://github.com/trnqlo85/SnapRec/releases/download/v1.0.0/demo.mp4) from the [v1.0.0 Release](https://github.com/trnqlo85/SnapRec/releases/tag/v1.0.0).

---

## Features

- **Instant Drag-to-Record**: Starts capturing the selected rectangle immediately on mouse release.
- **Zero Screen Dimming**: Transparent overlay keeps all built-in and external displays 100% clear while selecting.
- **Native `ScreenCaptureKit` Engine**: Captures crisp 60 fps Retina-scaled **MP4**, **MOV**, or looping **GIF** clips cropped strictly to your dragged region.
- **Multi-Display Ready**: Works seamlessly across your MacBook screen and external monitors.
- **Customizable Shortcuts**: Switch between `⌘⇧6` (default), `⌃⇧4`, `⌥⇧4`, or `⌘⇧3` from the menu bar.
- **Flexible Format & Save Folder**: Save to `~/Desktop` by default or pick any folder via **Save Location → Choose Folder...**; switch output between `.mp4`, `.mov`, and `.gif` anytime.
- **Optional Microphone Audio & Quick Permissions**: Toggle mic capture and jump straight to Screen Recording / Microphone settings from the menu bar.
- **Lightweight & Dependency-Free**: Pure Swift + AppKit + Carbon + ScreenCaptureKit; lives quietly in your menu bar (`LSUIElement`).

---

## Installation

> **Note:** Prebuilt downloads (`DMG`, `ZIP`, and Homebrew Cask) are compiled for **Apple Silicon (`arm64`)** on macOS 15+. Intel Macs can build natively from source using Option 3.

### Option 1: Homebrew (Recommended)

```bash
brew tap trnqlo85/snaprec https://github.com/trnqlo85/SnapRec
brew install --cask snaprec
```

### Option 2: Download DMG or ZIP

1. Download **`SnapRec-v1.0.0-macOS.dmg`** (or **`SnapRec-v1.0.0-macOS.zip`**) from the [Latest Release](https://github.com/trnqlo85/SnapRec/releases/latest).
2. Open the `.dmg` and drag **`SnapRec.app`** into **Applications** (or unzip the `.zip` and move **`SnapRec.app`** to `/Applications`).
3. Open **SnapRec** (if macOS warns about an unidentified developer on an ad-hoc signed app, right-click `SnapRec.app` → **Open**, or run `xattr -cr /Applications/SnapRec.app`).

### Option 3: Build from Source

Requires macOS 15+ with Xcode Command Line Tools (`swiftc`):

```bash
git clone https://github.com/trnqlo85/SnapRec.git
cd SnapRec
./build.sh
mv SnapRec.app /Applications/
open /Applications/SnapRec.app
```

---

## Shortcuts & Menu Bar Controls

<p align="center">
  <img src="assets/menubar-menu.png" alt="SnapRec menu bar controls and first-launch setup" width="100%">
</p>

| Action | Default Shortcut / Control |
| --- | --- |
| Start / Stop recording | **`⌘⇧6`** (`Command + Shift + 6`) |
| Cancel selection | **`Esc`** or **Right-Click** |
| Switch shortcut preset | Menu Bar → **Shortcut** (`⌘⇧6`, `⌃⇧4`, `⌥⇧4`, `⌘⇧3`) |
| Toggle microphone | Menu Bar → **Include Microphone Audio** |
| Switch output format | Menu Bar → **Format** (`MP4`, `MOV`, `GIF`) |
| Choose save folder | Menu Bar → **Save Location → Choose Folder...** / **Reset to Desktop** |
| Open recordings folder | Menu Bar → **Save Location → Open Save Folder** |
| Permission settings | Menu Bar → **Permissions** (**Screen Recording** / **Microphone**) |

---

## Permissions & Troubleshooting

- **Screen Recording Permission**: The first time you drag a region and release, macOS will ask for **Screen Recording** permission for **SnapRec** under **System Settings → Privacy & Security → Screen & System Audio Recording**. Enable **SnapRec** and reopen the app.
- **Rebuilding from Source (Ad-Hoc Signing)**: Because `./build.sh` ad-hoc signs the binary (`codesign --sign -` unless a `"SnapRec Local"` certificate exists in Keychain), rebuilding changes the binary's signature hash. If macOS rejects capture after an update even though the toggle looks enabled, open **SnapRec → Permissions → Screen Recording Settings...**, select **SnapRec**, click **`−`** to remove the stale entry, then click **`+`** to re-add `/Applications/SnapRec.app` (and click **Quit & Reopen**). You can also reset via Terminal:
  ```bash
  tccutil reset ScreenCapture com.local.SnapRec
  ```
- **Logs**: Runtime and capture diagnostics are written to `~/Library/Logs/SnapRec.log`.

---

## License

MIT © [trnqlo85](https://github.com/trnqlo85)

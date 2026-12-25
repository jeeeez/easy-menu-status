# Tide

A lightweight native macOS menu bar launcher and link router built with **Swift (AppKit + SwiftUI)**.

> Looking for the legacy Electron architecture? See tag [`v1.0.1-electron`](../../tags).

## Features

- **Ultra-lightweight**: ~5 MB `.app` bundle (no Electron/Chromium runtime)
- **Quick Command Palette**: non-activating `NSPanel` with global hotkey (`CommandOrControl+Space` by default), works across Spaces and fullscreen apps
- **Commands & Inline Calculator**:
  - Actions: `copy-value`, `execute-command`, `open-in-browser`, `browser-window` (`WKWebView`), `open-settings`, `quit-app`
  - Two-step confirmation for commands requiring input (e.g. `hello` → `Google hello` → execute)
  - Dynamic `{{CommandValue}}` labels with visible-only async refresh and per-command or global countdown styles (`number`, `background-fill`, `border-marquee`, `bottom-bar`) when `autoUpdateInterval > 0`
  - Built-in math expression evaluator (`+`, `-`, `*`/`×`, `/`/`÷`, `%`, `^`, parentheses)
- **Application Search**: scans `/Applications`, `~/Applications`, `/System/Applications`, and Finder with cached native icons and blacklist management (Tide commands rank above apps)
- **Browser Routing**: auto-discovers installed browsers (Chrome, Chromium, Dia, Edge, Brave, Arc, Vivaldi, Opera, Firefox, Safari, plus any macOS `https` handler) and their profiles; routes links by domain rules and detects missing browsers/profiles
- **Built-in Themes**: `Alfred Classic`, `Ulm`, `Celadon`, and `Urushi` — applied across both the Quick Command panel and Settings
- **Native Settings**: collapsible/resizable sidebar, icon picker with thumbnails, local icon import/rename/delete, `⌘S` save, `⌘R` reload, `⌘W` close with unsaved-changes prompt

## Build & Install

Requires macOS 13+ and Xcode Command Line Tools / Swift 5.9+.

```bash
native/Tide/scripts/build-app.sh
```

Output bundle: `native/Tide/build/Tide.app`

To install to `/Applications/Tide.app`:

```bash
pkill -x Tide 2>/dev/null || true
rm -rf /Applications/Tide.app
ditto native/Tide/build/Tide.app /Applications/Tide.app
xattr -cr /Applications/Tide.app
open /Applications/Tide.app
```

## Configuration & Logs

- Config file: `~/tide.config.json` (supports JSONC comments and trailing commas; backup written to `~/tide.config.json.bak`)
- Persistent local icons: `~/Library/Application Support/Tide/icons`
- Logs: `~/Library/Logs/Tide/` (`info.log`, `warn.log`, `error.log`, rotated at 2 MB)

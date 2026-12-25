# Tide

A lightweight native macOS menu bar launcher and browser link router built with **Swift (AppKit + SwiftUI)**.

**English** | [简体中文](./README.zh-CN.md)

> **Supported Platforms:** macOS 13.0+ (Ventura or later) · Apple Silicon (`arm64`)

---

## Features

- **Ultra-lightweight**: ~5.6 MB `.app` bundle, fast launch, minimal memory footprint
- **Quick Command Palette**:
  - Non-activating `NSPanel` that works across Spaces and fullscreen apps
  - Opens on the screen under your cursor; Settings opens on the same screen
  - Configurable global hotkey with built-in **keystroke recorder** (default `⌘ Space`)
  - Full editing shortcuts (`⌘C` / `⌘V` / `⌘X` / `⌘A` / `⌘Z` / `⇧⌘Z`)
- **Commands & Smart Matching**:
  - Actions: `copy-value`, `execute-command`, `open-in-browser`, `browser-window` (`WKWebView`), `open-settings`, `quit-app`
  - Two-step confirmation for commands requiring input (e.g. `hello` → `Google hello` → execute)
  - Template variables in URLs, shell commands, values, **labels**, and **descriptions**: `{{query}}`, `{{encodedQuery}}`, `{{rawQuery}}`, and `{{CommandValue}}`
  - Wildcard aliases (`*`, `open*`, `*jira*`) for flexible fallback matching with lower priority than exact/prefix matches
  - Tide commands always rank above system applications
  - Dynamic `{{CommandValue}}` async refresh (visible-only) with optional per-command or global countdown styles (`number`, `background-fill`, `border-marquee`, `bottom-bar`) when `autoUpdateInterval > 0`
  - Inline math expression evaluator (`+`, `-`, `*`/`×`, `/`/`÷`, `%`, `^`, parentheses)
- **Application Search**:
  - Scans `/Applications`, `~/Applications`, `/System/Applications`, and Finder
  - Cached native icons, instant filtering (`All` / `Allowed` / `Blocked`), and blacklist management
- **Browser Routing**:
  - Auto-discovers installed browsers (Chrome, Chromium, Dia, Edge, Brave, Arc, Vivaldi, Opera, Firefox, Safari, and any registered macOS `https` handler)
  - Cascading profile detection from Chromium `Local State` and Firefox `profiles.ini`
  - Domain-based routing rules with missing browser/profile status detection
  - Optional default browser registration (skips redundant prompts when already set)
- **Built-in Themes**:
  - `Alfred Classic`, `Ulm`, `Celadon`, and `Urushi` — applied across both the Quick Command panel and Settings
- **Icons**:
  - 16 built-in monochrome `currentColor` SVG icons (`wave`, `anchor`, `compass`, `bolt`, `sparkle`, `terminal`, `command`, `moon`, `sun`, `leaf`, `coffee`, `orbit`, `cat`, `flame`, `snowflake`, `figure.run.circle.fill`)
  - Default tint follows the current theme accent color; optional custom hex color & size in Icon Settings
  - Tabbed icon picker (`Built-in` / `Local`) with live thumbnails, clipboard paste (auto-disabled when no image), file import, rename (updates config references), reveal in Finder, and delete
- **Native Settings & Localization**:
  - Collapsible and resizable sidebar (click the top Tide icon to toggle, drag the divider to resize)
  - Clickable config path at the bottom of the sidebar to copy to clipboard
  - Keyboard shortcuts: `⌘S` save, `⌘R` reload, `⌘W` close (with unsaved-changes prompt)
  - Built-in **English** and **简体中文** language packs

---

## Requirements

- macOS 13.0 (Ventura) or later
- Apple Silicon (`arm64`) Mac (Intel `x86_64` builds are not configured by default in `build-app.sh`)
- Xcode / Xcode Command Line Tools (Swift 5.9+)

---

## Build & Install

```bash
native/Tide/scripts/build-app.sh
```

The built bundle is written to `native/Tide/build/Tide.app`.

To install (or update) `/Applications/Tide.app`:

```bash
pkill -x Tide 2>/dev/null || true
rm -rf /Applications/Tide.app
ditto native/Tide/build/Tide.app /Applications/Tide.app
xattr -cr /Applications/Tide.app
open /Applications/Tide.app
```

---

## Configuration & Logs

- **Config file**: `~/tide.config.json` (supports JSONC comments & trailing commas; automatic backup at `~/tide.config.json.bak`)
- **Local icons**: `~/Library/Application Support/Tide/icons`
- **Logs**: `~/Library/Logs/Tide/` (`info.log`, `warn.log`, `error.log`, rotated at 2 MB)

---

## Contributing

### Project Structure

```text
assets/
  icon.icns                # App icon
  icons/                   # Built-in currentColor SVG icons
native/Tide/
  Package.swift            # Swift Package manifest
  scripts/build-app.sh     # Release build & .app bundler
  Sources/Tide/
    AppMain.swift          # Entry point & main menu (File / Edit)
    Models/                # Config schema & built-in theme tokens
    Core/                  # Controller, hotkeys, search, routing, icons, math, i18n
      Locales/             # Language packs (LocaleEN, LocaleZHHans)
    UI/                    # Quick Command panel, Settings window, styled controls, WKWebView
```

### Workflow

1. Fork or branch from `main`.
2. Keep changes focused and consistent with existing SwiftUI / AppKit conventions.
3. For new UI strings, add keys to both `LocaleEN.swift` and `LocaleZHHans.swift` instead of hardcoding text.
4. Build and verify locally with `native/Tide/scripts/build-app.sh` and smoke-test the installed app.
5. Open a pull request with a concise description of your change.

---

## License

MIT

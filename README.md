## Starting Development

Use Node.js 22.12.0 or newer for Electron 45 tooling.

Start the app in the `dev` environment:

```bash
npm start
```

## Settings UI

Open Quick Command and run `Settings` to edit `~/tide.config.json`
without changing the file manually. The editor supports General, Quick
Command, Commands, Open in Browser, Web Search, Tray Menu, and Custom Themes
settings. Use the Save button or `CommandOrControl+S` to apply changes
immediately.

Before each save, Tide copies the previous configuration to
`~/tide.config.json.bak` and then replaces the active file atomically. On the
first Tide launch, an existing `~/easy-tray.config.json` is copied to the new
location for compatibility.
The settings editor writes standard JSON, so comments from the original file
are not retained after saving.

## Quick Command

Press `CommandOrControl+Shift+Space` to open the quick command window. By
default, any text searches Google. You can also prefix input with a configured
command, for example:

```text
g electron globalShortcut
```

Add `quickCommand` to `~/tide.config.json` to customize the shortcut,
default command, web search engines, and Alfred-style commands:

```json
{
  "quickCommand": {
    "shortcut": "CommandOrControl+Shift+Space",
    "defaultCommand": "g",
    "theme": "alfred-classic",
    "appSearch": {
      "enabled": true
    },
    "openInBrowser": {
      "interceptSystemLinks": true,
      "registerAsDefaultBrowser": true,
      "profiles": [
        {
          "id": "Profile-1",
          "name": "Work",
          "profileDirectory": "Profile 11",
          "path": "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
        },
        {
          "id": "Profile-2",
          "name": "Personal",
          "profileDirectory": "Default",
          "path": "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
        }
      ],
      "domainProfiles": [
        {
          "domains": ["ringcentral.com", "*.ringcentral.com"],
          "profileId": "Profile-1"
        },
        {
          "domains": ["google.com", "*.google.com"],
          "profileId": "Profile-2"
        }
      ],
      "defaultProfileId": "Profile-1"
    },
    "commands": [
      {
        "name": "rc",
        "label": "RingCentral",
        "icon": "ringcentral.svg",
        "aliases": ["ringcentral"],
        "description": "Open",
        "action": "browser-window",
        "url": "https://app.ringcentral.com/",
        "size": "maximized"
      },
      {
        "name": "email",
        "label": "Work Email",
        "description": "Copy",
        "action": "copy-value",
        "value": "jeff.li@ringcentral.com"
      },
      {
        "name": "OKta Code",
        "label": "{{CommandValue}}",
        "aliases": ["otp", "totp", "code"],
        "description": "Copy",
        "action": "copy-value",
        "command": "~/Tools/totp/bin/totp-darwin-amd64 rc",
        "value": "{{CommandValue}}",
        "requiresInput": false,
        "autoUpdateInterval": 10000
      },
      {
        "name": "config",
        "label": "Open Config",
        "description": "Run",
        "action": "execute-command",
        "command": "open -a Cursor ~/tide.config.json"
      },
      {
        "name": "chrome",
        "label": "Chrome Auto Profile",
        "aliases": ["c"],
        "description": "Chrome",
        "action": "open-in-browser"
      },
      {
        "name": "fiji",
        "label": "Jira FIJI",
        "aliases": ["FIJI"],
        "description": "Jira",
        "action": "open-in-browser",
        "url": "https://jira.ringcentral.com/browse/{{query}}"
      }
    ],
    "webSearch": {
      "defaultEngine": "g",
      "engines": [
        {
          "name": "Google",
          "command": "g",
          "aliases": ["google", "web"],
          "url": "https://www.google.com/search?q={{query}}",
          "openIn": "external"
        },
        {
          "name": "DuckDuckGo",
          "command": "d",
          "aliases": ["duck"],
          "url": "https://duckduckgo.com/?q={{query}}",
          "openIn": "external"
        }
      ]
    }
  }
}
```

Within `quickCommand.commands`, `name` is the canonical text entered in Quick
Command. Results show `name / label` as the primary text, `description` as the
supporting text below it, the configured `icon` at the left edge, and `action`
at the right edge. For `copy-value` and `execute-command`, `command` contains
the local shell command to run.

Custom icon files belong in Tide's persistent icon directory. On macOS the
fixed location is
`~/Library/Application Support/Tide/icons`. Existing icons from
`~/Library/Application Support/easy-menu-status/icons` are copied there on
first use. This directory is
outside the installed App bundle, so replacing or reinstalling the App does not
remove it. In Settings, an Icon field can import an image with the Finder
picker, the Paste Image button, `Command+V` in the drop zone, or a drag from
Finder or a webpage. Every imported image is decoded, resized when necessary,
converted to PNG, and saved in that directory; only the generated filename is
written to the configuration. The Finder picker, clipboard paste, and Finder
or webpage drag imports accept simple, static, self-contained SVG files up to
2 MB. SVG content is validated and rasterized to PNG instead of being stored
as active XML. Webpage URL imports accept public HTTPS images, including
responses served as `image/svg+xml`.
Imported images also appear in the Icon dropdown with thumbnails. The
`Manage Local…` action can delete any stored image without assigning it to the
current field, or reveal the image in Finder. Deletion preserves configuration
references, which then display the default icon.

A non-absolute `icon` such as `ringcentral.svg` is resolved from the persistent
directory first, then from the bundled `assets/icons` directory. Built-in names
include `cat`, `flame`, `snowflake`, and `figure.run.circle.fill`. Existing
absolute and `~/` paths remain supported for backward compatibility, but the
Settings import controls keep custom resources persistent and the JSON
configuration portable. Missing or invalid Quick Command icons fall back to an
action-specific symbol; the tray uses the bundled default icon.

On macOS, application search is enabled by default. Tide indexes apps in
`~/Applications`, `/Applications`, and `/System/Applications`, then mixes App
matches into Quick Command results. Select an App with the arrow keys and press
`Enter` to open it. Set `quickCommand.appSearch.enabled` to `false` to disable
App results.

### Quick Command Themes

Set `quickCommand.theme` to any built-in theme:

- `alfred-classic`: charcoal surfaces, warm input, and orange accents.
- `ulm`: light industrial housing, tactile dark keys, and an orange indicator.
- `celadon`: soft blue-green glaze, porcelain-white selection, and rounded shapes.
- `urushi`: black lacquer, vermilion selection, gold details, and serif type.

The theme applies to the whole app: the Quick Command panel, Settings, and the
Theme Editor. In custom themes, solid hex values for `color.panel`,
`color.text`, `color.accent`, `color.itemActive`, and `color.itemActiveText`,
plus `typography.fontFamily`, also carry over to app windows. Text colors that
would be unreadable there are replaced automatically.

Unknown theme names fall back to `alfred-classic`. To create a custom theme,
add it to `quickCommand.themes`, inherit from a built-in preset, then select its
name:

```json
{
  "quickCommand": {
    "theme": "work",
    "themes": {
      "work": {
        "extends": "alfred-classic",
        "tokens": {
          "color.panel": "rgba(35, 40, 49, 0.96)",
          "color.input": "#303846",
          "color.accent": "#5bc0be",
          "color.itemActive": "#3f4a5a",
          "color.itemActiveBorder": "#5bc0be",
          "color.itemActiveHover": "#4b596c",
          "color.itemActiveHoverBorder": "#83d6d0",
          "radius.panel": 10,
          "radius.item": 6,
          "density.itemHeight": 50,
          "effect.blur": 28,
          "motion.duration": 140
        }
      }
    }
  }
}
```

Supported custom token groups:

- `color.*`: `panel`, `panelRaised`, `input`, `inputFocus`, `inputText`,
  `text`, `muted`, `border`, `accent`, `accentStrong`, `danger`, `item`,
  `itemHover`, `itemActive`, `itemActiveBorder`, `itemActiveText`,
  `itemActiveHover`, `itemActiveHoverBorder`, `itemActiveHoverText`, `tag`,
  `tagText`, `tagActive`, `tagActiveText`, `placeholder`, `selection`, `icon`,
  and `iconGlyph`.
- `radius.*`: `panel`, `input`, `item`, `tag`, and `icon`.
- `border.*`: `panelWidth`, `inputWidth`, and `itemWidth`.
- `density.*`: `itemHeight`, `inputMinHeight`, and `pagePadding`.
- `typography.*`: `fontFamily`, `inputSize`, `inputWeight`, and `itemSize`.
- `effect.*`: `blur`, `saturation`, `panelShadow`, `inputShadow`, and
  `activeShadow`.
- `motion.duration`: transition duration for interactive states.

Numeric dimensions are interpreted as pixels, while numeric
`motion.duration` values are interpreted as milliseconds. Unsupported tokens
and unsafe CSS values are ignored.

Result row colors follow `active-hover > active > hover`. Ordinary hover
styles only apply to unselected rows. For a selected row under the pointer,
`color.itemActiveHover`, `color.itemActiveHoverBorder`, and
`color.itemActiveHoverText` override its active background, border, and text.
Each omitted active-hover color falls back to the corresponding active color.
Keyboard focus alone keeps the active row colors.

During development, built-in themes can be previewed without invoking an
action at `http://localhost:1212/?page=quick-command&theme=celadon`. Replace
`celadon` with any built-in theme ID.

Supported command actions:

- `open-in-browser`: open a URL or search query in a configured browser profile.
- `browser-window`: open a URL inside Tide.
- `copy-value`: copy static or generated text to the clipboard.
- `execute-command`: run a local shell command.
- `open-in-browser`: open a URL with the browser profile selected by domain.
- `open-settings`: open the Tide settings editor.
- `quit-app`: quit Tide.

When input matches a command by partial command text or alias, the first
`Enter` completes the canonical command prefix and the next `Enter` executes it.
Commands that require input only execute after a query is present. For example,
typing `FIJI-103480` with the `fiji` command selected first becomes
`fiji FIJI-103480`, then the next `Enter` opens the Jira URL.

Use `{{query}}` or `{{encodedQuery}}` for URL-encoded text, and `{{rawQuery}}`
for the unencoded input. For `copy-value`, `{{CommandValue}}` is the output of
`command`; it can be used in `label` and `value`. When `label` contains
`{{CommandValue}}`, the displayed value refreshes once when shown; set
`autoUpdateInterval` in milliseconds (greater than `0`) to enable periodic
refresh and countdown. Set `countdownStyle` on a command to `number`,
`background-fill`, `border-marquee`, or `bottom-bar` to override the global
`quickCommand.countdownStyle` for that command. Leave it unset (`Auto`
in Settings) to follow the global style. Legacy `web-search` actions are
automatically migrated to `open-in-browser` (or `browser-window` when `openIn`
is set to `browser-window`).

For `open-in-browser`, each entry in `openInBrowser.profiles` defines an
immutable `id`, a display `name`, the Chrome `profileDirectory`, and the browser
executable `path`. Only `profileDirectory` is passed to Chrome as
`--profile-directory`; `domainProfiles[].profileId` and `defaultProfileId`
reference the stable `id`, so renaming the display name does not break routing.
The Settings editor generates IDs as `Profile-1`, `Profile-2`, and so on.
`domainProfiles` selects a profile for exact domains or wildcards such as
`*.ringcentral.com`, and `defaultProfileId` handles everything else. Input URLs
without a protocol automatically get `https://` added. For example,
`chrome app.ringcentral.com` opens `https://app.ringcentral.com` with the
matching profile. You can also set `url` as a command template, for example
`fiji FIJI-103480` opens
`https://jira.ringcentral.com/browse/FIJI-103480` through the same profile
rules. Typing a URL directly into Quick Command and pressing `Enter` also runs
`open-in-browser`; an explicit command prefix still takes precedence.

## System Link Routing

System-level link interception only works when Tide is registered as the
default handler for `http` and `https`. In `quickCommand.openInBrowser`, enable
both `interceptSystemLinks` and `registerAsDefaultBrowser`, then package and
install the app. System links reuse the same `profiles`, `domainProfiles`, and
`defaultProfileId` configuration used by Quick Command.

```json
{
  "quickCommand": {
    "openInBrowser": {
      "interceptSystemLinks": true,
      "registerAsDefaultBrowser": true
    }
  }
}
```

When enabled, a system click on `app.ringcentral.com` is routed through Tide
and opened in Chrome with the matched profile. Links without a matched domain use
`defaultProfileId`. Development builds skip default-browser registration; use
the packaged app for real system link interception.

Local file targets are also supported when they reach Tide. For example,
`chrome /Users/me/Documents/report.html` and a macOS `open-file` event are
forwarded using the default browser profile. Registering Tide as the default
browser only covers `http` and `https`; macOS still chooses handlers for raw files
by file type, so it does not make Tide the default app for every file.

## Packaging for Production

To package apps for the local platform:

```bash
npm run package
```

To package app for Mac

```base
npm run package -- --mac
```

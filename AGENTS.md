# Notch Notes — agent guide

macOS menu-bar app: a personal notes "island" that lives in the MacBook camera notch. SwiftUI hosted in a borderless, non-activating `NSPanel` above the menu bar. No Dock icon.

Design canvas (Turkish mockups, v3 is current): https://claude.ai/artifact/6w8QD69rpUdbnBrVKi9avD

## Build, run, install

```bash
swift build                                   # debug build
"$(swift build --show-bin-path)/NotchNotes"   # run debug binary (quit the installed app first)
./scripts/bundle.sh                           # release build → ~/Applications/Notch Notes.app (ad-hoc)
./scripts/release.sh                          # universal, Developer ID signed, notarized → build/NotchNotes.zip
swift scripts/make-icon.swift .               # redraw Resources/AppIcon.icns
```

- The user runs `~/Applications/Notch Notes.app` at login (the in-app **Open at Login** toggle, `LoginItem.swift`). After a code change: `pkill -f "Notch Notes.app/Contents/MacOS/NotchNotes"; ./scripts/bundle.sh && open ~/Applications/"Notch Notes.app"`.
- Only one copy runs at a time (bundle-ID check in `main.swift`). The bare debug binary has no bundle ID, so it can run alongside the installed app, and you get two islands.
- Quit the app from the menu bar icon, or by right-clicking the top row, and choosing **Quit Notch Notes**.
- There are no tests. Verify with `swift build` and by launching the app.
- Screenshots work with `screencapture -x -R x,y,w,h` (CG coordinates). With **Hide in Screen Sharing** on, the island is left out of every capture: turn it off (`defaults write app.notchnotes.NotchNotes hidesFromScreenCapture -bool false`, relaunch) to screenshot it.
- Previously screenshots failed here because this machine had no Screen Recording permission. Check the window with `CGWindowListCopyWindowInfo` (owner "Notch Notes", layer 27), then ask the user to look.

## Releasing

Public repo `cagdarts/notch-notes`, MIT. README's download link is `https://github.com/cagdarts/notch-notes/releases/latest/download/NotchNotes.zip`, so the release asset must always be named exactly **`NotchNotes.zip`**. Publishing is public: confirm with the user before pushing, tagging or creating a release.

1. Bump `VERSION` / `BUILD_NUMBER` in `scripts/make-app.sh`, commit.
2. `./scripts/release.sh`: universal build (must print `Architectures: x86_64 arm64`), Developer ID signing with hardened runtime (no entitlements), notarization with the keychain profile `prog-player-notary` (team `FDH6MWPL9X`, shared with the user's other apps), staple, `spctl` check (must say `source=Notarized Developer ID`), and a `ditto` zip of the stapled app. The user creates or renews the profile with `xcrun notarytool store-credentials` in their own terminal. Never ask for, type or store the password.
3. `gh release create vX.Y.Z build/NotchNotes.zip -R cagdarts/notch-notes --target "$(git rev-parse HEAD)" --title "Notch Notes X.Y.Z" --notes-file <notes.md>` (the full SHA; a short one is rejected).
4. Check the public link: `curl -sSL -o /dev/null -w '%{http_code} %{size_download}\n' https://github.com/cagdarts/notch-notes/releases/latest/download/NotchNotes.zip`.

The app makes no network connections. If a feature ever does, update `PRIVACY.md` and the README's Privacy section.

## Toolchain constraints

- Only Command Line Tools are installed, not full Xcode. The SwiftUI macro plugins are missing.
  - **Do not use `@State`**: it fails with "SwiftUIMacros.StateMacro could not be found". Use `@StateObject private var x = Flag()` (`Flag` is in `IslandView.swift`), or put the state on `IslandModel`.
  - `@FocusState`, `@Published`, `@EnvironmentObject` and `@StateObject` all work.
- Swift tools 5.9, Swift 5 language mode, macOS 14 minimum.
- `swift build` prints harmless `ld: warning: search path ... not found` lines.

## Layout of the code (`Sources/NotchNotes/`)

| File | Role |
|---|---|
| `main.swift` | Single-instance guard, `.accessory` activation policy, run loop |
| `AppDelegate.swift` | One `IslandModel` + `NotchPanelController` per screen (by display ID), sharing one `NoteStore`; adds/removes islands on screen changes, keeps only one open, syncs the privacy eye; registers the ⌥⇧N hotkey |
| `HotKey.swift` | Carbon `RegisterEventHotKey` (no Accessibility permission needed) |
| `ScreenSettings.swift` | Which screens show an island (UserDefaults `hiddenScreens`, by screen name; new screens on; the last shown screen can't be turned off), and **Hide in Screen Sharing** (UserDefaults `hidesFromScreenCapture`, default on; sets each panel's `sharingType` to `.none`) |
| `StatusItem.swift` | Menu bar icon (`note.text`); its menu mirrors the top row's right-click menu plus open/close |
| `LoginItem.swift` | "Open at Login" via `SMAppService.mainApp`; opens Login Items settings if approval is needed |
| `NotchGeometry.swift` | Notch width/height from `NSScreen.safeAreaInsets` / `auxiliaryTop*Area`; pill fallback on screens without a notch |
| `IslandModel.swift` | UI state: `isOpen`, `openHeight` (UserDefaults `openHeight`), `hidesCollapsedNotes` (UserDefaults `hidesCollapsedNotes`), draft, toast |
| `NotchPanel.swift` | `NSPanel` setup, mouse pass-through, click-outside-to-close, focus hand-off |
| `IslandView.swift` | All SwiftUI views: `IslandView`, `TopBar`, `PinnedStrip`, `OpenPanel`, `NoteRow`, `ResizeGrip` |
| `NoteStore.swift` | Markdown files on disk; cached `sorted` / `pinned` |

## Behaviour that must not regress

- **One island per screen.** Islands on screens that stay connected are never rebuilt on screen changes (no blink). ⌥⇧N and relaunch open the island under the pointer; opening one closes the others. Right-click the top row → **Show On** turns screens off; if every connected screen is off, all are shown.
- **Window never resizes or hides on open/close.** It has a fixed size (open width + margins × max height) and is only re-framed when the screen changes. Resizing or `orderOut`/`orderFront` on toggle made the top-row icons blink.
- **Mouse pass-through:** `ignoresMouseEvents` is true except while the pointer is over the island's current outline (`islandRect()`). This keeps the transparent window from blocking menu bar icons next to the notch. Don't switch it mid-drag.
- **Focus hand-off on close:** `resignKey()` and re-activate the previously frontmost app. The `orderOut`/`orderFront` step runs only as a fallback.
- **Saving notes:** a failed disk write must not clear the draft. A failed Trash must not drop the note from the list.
- **Note identity:** a note's id is its **file name** (front matter `id` is ignored on read). Renamed files keep working.

## Product / design decisions (from the user)

- **UI strings are English** in code. The design canvas is in Turkish; don't translate the canvas.
- The user has a MacBook Air 13" with a crowded menu bar, so the top row stays minimal.
  - Left wing: privacy eye. `eye.slash` means note text is hidden while collapsed.
  - Right wing: open/close chevron.
  - Both are 22 pt gray-white circles. No `+` button, no yellow chevron.
  - The user asked for a menu bar icon too (2026-12-04). Keep its menu in step with the top row's right-click menu.
- The strip under the notch shows the first pinned note plus "+n". With nothing pinned it shows the newest note (no icon) plus "+n". It is hidden when there are no notes or the eye is off. It has no empty-state text.
- The open panel is 520 pt wide. Height is user-set with the bottom grip (200–660 pt, default 360, double-click resets).
  - With zero notes the panel is compact: header plus input only, no list or grip.
  - No hashtag suggestion chips. Inline `#tags` in the text still work.
- Shortcuts: ⌥⇧N toggles from anywhere (launching the app again from Spotlight/Finder also opens it), ↩ saves, ⇧↩ inserts a new line (`NotchPanel.sendEvent`), ⌘↩ saves and pins, esc or a click outside closes.
- Click a note in the list to edit it inline (text plus `#tags`). ↩ or clicking elsewhere saves; esc cancels the edit (a second esc closes). Emptying the text cancels rather than deletes. The edit field has no line limit (a capped vertical TextField does not scroll with the mouse wheel); the list scrolls instead. Esc goes through `IslandModel.escape()`, which handles each key event once.
- The user prefers minimal chrome. Remove empty states and helper rows rather than adding them.
- Accent color is `#FFD60A`, used for the pin, Save button and icon background.

## Storage format

`~/Notes/Notch/<yyyy-MM-dd-HHmmss>.md`, one note per file:

```markdown
---
id: 2026-11-20-101500
created: 2026-11-20T07:15:00Z
pinned: true
tags: [work, idea]
---
Note text (tags are stripped from the body and kept in front matter)
```

Other apps may edit this folder. The store reloads it each time the island opens.

## Conventions

- Commit only when the user asks. Branch: `main`. Remote: `cagdarts/notch-notes` on GitHub (public).
- Keep `README.md` (user-facing), `PRIVACY.md` and this file in sync when behaviour changes.

<h1 align="center">Notch Notes</h1>

<p align="center">
  Quick notes that live in your MacBook's notch.
</p>

<p align="center">
  <a href="https://github.com/cagdarts/notch-notes/releases/latest/download/NotchNotes.zip"><b>⬇ Download Notch Notes for macOS</b></a><br>
  Free · Open source (MIT) · Notarized by Apple · macOS 14 or later · Apple silicon and Intel
</p>

## Why Notch Notes

- **Capture a thought in two seconds.** Press `⌥⇧N` from any app, type, press `↩`. The island closes and you're back where you were, with no window to find and no app to switch to.
- **Uses space you already lost.** The notch sits idle on every MacBook. Notch Notes puts it to work and keeps the rest of your menu bar free.
- **What matters stays in sight.** Pin a note and its first line sits right under the notch, all day.
- **Private by default.** No account and no cloud. The app never goes online. One click on the eye hides note text when someone is looking at your screen.
- **Your notes are just files.** Every note is a Markdown file in `~/Notes/Notch/`. Open them in any editor, search them with Spotlight, or sync and back them up however you like. There's no lock-in.
- **Light and quiet.** It lives in the notch and the menu bar, with no Dock icon and no permissions to grant.

## Screenshots

**Collapsed:** the first pinned note sits under the notch, with a count of the other pinned notes.

<img src="docs/collapsed.png" width="320" alt="Collapsed island showing a pinned note under the notch">

**Privacy:** the eye hides note text while the island is collapsed.

<img src="docs/private.png" width="320" alt="Collapsed island with the privacy eye turned on">

**Open:** type a note with inline `#tags`, then press `↩` to save or `⌘↩` to save and pin.

<img src="docs/open.png" width="560" alt="Open island with the note input and a list of pinned and tagged notes">

## Download and install

1. [Download `NotchNotes.zip`](https://github.com/cagdarts/notch-notes/releases/latest/download/NotchNotes.zip) from the latest release.
2. Unzip it and move **Notch Notes.app** to your **Applications** folder.
3. Open it. It's signed and notarized, so macOS opens it without security warnings.
4. Optional: choose **Open at Login** from the menu bar icon so it's always there.

All versions are on the [Releases page](https://github.com/cagdarts/notch-notes/releases).

## Features

- **Quick capture from anywhere:** `⌥⇧N` opens and closes the island. `↩` saves, `⇧↩` adds a new line, `⌘↩` saves and pins, and `esc` or a click outside closes it.
- **Strip under the notch:** the first pinned note shows under the notch, plus how many more are pinned. With nothing pinned, it shows your newest note. The eye turns it on and off.
- **Tags:** write `#work` or `#idea` anywhere in a note. Tags show under each note and are saved in the file's front matter.
- **Standard editing shortcuts:** `⌘V`, `⌘C`, `⌘X`, `⌘A`, `⌘Z` and `⇧⌘Z` work in the note field.
- **Edit in place:** click a note to edit it. `↩` or clicking elsewhere saves, `⇧↩` adds a new line, and `esc` cancels. Long notes grow to full length and the list scrolls.
- **Pin and delete:** use the pin next to each note, or the trash button that appears on hover. Deleted notes go to the macOS Trash.
- **Resizable:** drag the grip at the bottom to set the height (double-click resets it).
- **Every screen:** each display gets its own island. Screens without a notch get a small pill under the menu bar. `⌥⇧N` opens the island on the screen you're using, and **Show On** picks which screens have one.
- **Hide in Screen Sharing:** keeps the island out of screen sharing (Teams, Zoom, Meet, including in the browser), recordings and screenshots, while you still see it on your Mac. It is on by default; turn it off from the menu bar icon when you want the island in a screenshot.
- **Menu bar icon:** open/close, Open Notes Folder, Reset Height, Show On, Hide in Screen Sharing, Open at Login and Quit. Right-clicking the island's top row shows the same menu.
- **Works with other apps:** other tools can edit `~/Notes/Notch/` too. The island reloads the folder every time it opens.

## Privacy

Notch Notes collects nothing, sends nothing and tracks nothing.

- Notes are plain Markdown files on your Mac, in `~/Notes/Notch/`.
- No network connections, accounts, analytics, telemetry or third-party SDKs.
- No special permissions: no Accessibility, no Screen Recording.

Read the full [privacy policy](PRIVACY.md).

## Note format

One file per note, named by when it was created:

```markdown
---
id: 2026-11-20-101500
created: 2026-11-20T07:15:00Z
pinned: true
tags: [work, idea]
---
Note text (tags are moved out of the text and kept in front matter)
```

A note is identified by its file name, so renaming a file in Finder keeps it working.

## Build from source

Requires macOS 14 and Swift 5.9 (the Command Line Tools are enough; full Xcode is not needed).

```bash
git clone https://github.com/cagdarts/notch-notes.git
cd notch-notes
./scripts/bundle.sh   # builds and installs ~/Applications/Notch Notes.app (ad-hoc signed)
```

For development, run the debug build directly (quit the installed app first):

```bash
swift build && "$(swift build --show-bin-path)/NotchNotes"
```

To make a signed, notarized release zip (needs a Developer ID certificate and a `notarytool` keychain profile):

```bash
./scripts/release.sh   # → build/NotchNotes.zip
```

### Project structure

- `Sources/NotchNotes/`: the app (SwiftUI in a borderless, non-activating `NSPanel` above the menu bar)
- `scripts/make-app.sh`: builds the `.app` bundle. `bundle.sh` installs it locally, and `release.sh` signs, notarizes and zips it.
- `scripts/make-icon.swift`: draws the app icon (`Resources/AppIcon.icns`)
- `docs/`: screenshots

## License

[MIT](LICENSE) © 2026 Çağdaş Ağırtaş

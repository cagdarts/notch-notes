# Notch Notes Privacy Policy

*Last updated: 4 December 2026*

Notch Notes is a free, open-source macOS app for quick notes in the MacBook notch.
In short, **the app doesn't collect, track or share anything.** Your notes stay on
your Mac, and the developer never receives any information about you or what you write.

## What the app doesn't do

- No accounts, sign-ups or logins.
- No network connections. The app never goes online, not even to check for updates.
- No analytics, telemetry, crash reporting, advertising or tracking of any kind.
- No third-party SDKs. You can check the [source code](https://github.com/cagdarts/notch-notes) yourself.

## What stays on your Mac

- **Your notes** are plain Markdown files in `~/Notes/Notch/`, one file per note.
  You can open, edit, back up or sync that folder with any tool you like. Deleting
  a note moves its file to the Trash, so you can still restore it.
- **Settings** (island height, the privacy eye, which screens show the island) are kept
  in the app's preferences on your Mac (`app.notchnotes.NotchNotes`).

If you put `~/Notes/Notch/` inside a synced folder (iCloud Drive, Dropbox and so on), that
service's own privacy policy applies to the files. Notch Notes itself doesn't sync anything.

## Permissions

Notch Notes asks for no special permissions: no Accessibility, Screen Recording, contacts,
location, camera or microphone access. The global shortcut (⌥⇧N) uses the standard macOS
hot key API, which needs no permission. **Open at Login** uses the system's Login Items
list, which you can manage in System Settings → General → Login Items.

## Screen sharing

With **Hide in Screen Sharing** on (the default), macOS keeps the island out of screen sharing, recordings and
screenshots, so the people you share your screen with don't see your notes. The menu bar icon
itself may still appear, because macOS draws the menu bar. To be completely sure, share a single
window or browser tab instead of your whole screen.

## Removing everything

Quit the app, delete **Notch Notes.app**, and delete `~/Notes/Notch/` if you no longer want
your notes. To clear the settings too, run `defaults delete app.notchnotes.NotchNotes`.

## Contact

Questions or concerns: open an issue on [GitHub](https://github.com/cagdarts/notch-notes/issues).

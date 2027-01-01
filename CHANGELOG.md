# Changelog

All notable user-facing changes to Paper to me are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and version numbers follow
[Semantic Versioning](https://semver.org/).

## [1.2.0] - 2027-01-01

### Added

- New menu "to-me Family": opens the other to-me apps on your Mac, also the ones inside Utility to me. If an app is
  missing, "Learn More" opens its page on GitHub in your browser.

## [1.1.1] - 2027-01-01

### Changed

- The start view looks like in the other to-me apps: the tagline is smaller and the line of text below it is gray.
- The window framework now comes from [ToMeKit](https://github.com/Hank1210/to-me-kit), the package shared by the to-me
  apps.

## [1.1.0] - 2026-12-31

### Changed

- New users start with recognition set to "Local", or "Off" if the Mac does not support it. Before, "Claude" was selected and
  became active as soon as an API key was stored. Now you choose "Claude" yourself. If you already use Claude, your
  setting stays the same. If you have not stored an API key, "Local" is now used if your Mac supports it.
- With recognition set to "Off", the app never suggests or uses Claude. Before, "Recognise content now" and "Rename" used
  Claude if a key was stored and the local model was not available.

## [1.0.1] - 2026-12-31

### Security

- Requests to Anthropic are no longer stored in the network cache of macOS. Before, the cache in
  `~/Library/Caches/io.github.papertome.app/` could contain your API key, the pages sent to Claude and the answers without
  encryption. The app deletes this old cache when it starts.

### Added

- `PRIVACY.md` describes what is sent and what is stored on your Mac.

## [1.0.0] - 2026-12-29

First version published as a download. The changes are compared with version 0.1, which had to be built from source.

### Added

- New window design, turned on by default: recently filed documents in a sidebar, the pages in the middle, all settings in an
  inspector on the right, and a status bar that shows whether documents stay on your Mac. To go back to the previous
  design, turn off "New design" under Settings → General.
- In the new design: zoom for the previews (⌘+ and ⌘−) and menu commands for "New Scan" (⌘N), "Add File…" (⌘O) and
  "Save" (⌘S).
- The language setting can follow the language of your Mac. This is the default unless you have chosen a language.

### Changed

- The "Rename" button after splitting or joining documents shows whether Claude or the local model is used.

### Fixed

- With recognition set to "Off", splitting or joining documents no longer renames them automatically. Before, pages could
  be sent to Claude in this case if an API key was stored and Apple's local model was not available.
- The document feeder can be selected even if the scanner did not answer when the app started. Before, only the flatbed
  was offered.
- macOS shows its permission requests in German or English, matching your language. Before, they were always in German.

### Known limits

- The new design has not been tested on macOS 14 yet. If something does not work there, turn off "New design"
  under Settings → General.
- Only the Epson WF-2960 has been tested as a scanner.

[1.0.0]: https://github.com/Hank1210/paper-to-me/releases/tag/v1.0.0

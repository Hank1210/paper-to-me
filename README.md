<p align="center">
  <img src="PaperToMe/Support/AppIcon-1024.png" alt="Paper to me app icon" width="160">
</p>

# Paper to me

A native macOS app that scans paper documents on your network scanner. It turns each scan into a searchable PDF, gives it a meaningful file name and files it in a local folder.

```text
26-11-14_IN_CityPower_Annual-statement_a3f9c2.pdf
```

The app needs no server, no cloud storage and no account. Your documents stay on your Mac unless you choose cloud recognition with Claude.

Paper to me is the sister app of [PDF to me](https://github.com/Hank1210/pdf-to-me) and [Pic to me](https://github.com/Hank1210/pic-to-me).

## Features

- **Scan over Wi-Fi.** The app speaks eSCL (AirScan) over HTTPS. It works with the flatbed and with the automatic document feeder (ADF).

- **Manual duplex.** Scan the fronts, flip the stack, scan the backs. The app puts the pages back in the right order. This works even if your feeder only scans one side.

- **Blank page detection.** Blank pages are set aside, never deleted silently.

- **Searchable PDFs.** Text recognition (Apple Vision) runs on your Mac. The text is embedded as an invisible layer, so Spotlight finds your documents.

- **Content recognition and naming.** The app suggests the document type, sender, a short title and the document date. You can edit every suggestion before filing.

- **Batch splitting.** A stack of several letters is split into separate documents. This needs Claude. You can adjust split points by hand, and a printable separator sheet is included.

- **Import PDFs and images.** Drag files into the window, including straight from the Photos app. PDF pages that already contain text are kept unchanged.

- **Recognize later.** You can rename documents that were filed without recognition afterwards.

- **German and English user interface.** The app follows the language of your Mac unless you choose one in Settings.

- **Everything in one window.** Recently filed documents on the left, your pages in the middle and all settings on the right.

## The main window

- **Sidebar:** the latest PDFs from your storage folder, and "Recognise Later…". The app reads the folder and stores no list of its own.

- **Canvas:** pages and documents, with zoom. The bar at the bottom always holds the next step, for example "Scan", "Done" or "Save".

- **Inspector:** file name details of the selected document, recognition mode, scan settings and storage folder.

- **Status bar:** the scanner, the number of pages, and whether documents stay on your Mac.

| Shortcut | What it does |
| --- | --- |
| Return | The next step, as shown on the large button |
| ⌘O | Add a PDF or an image |
| ⌘S | Save the documents to the storage folder |
| ⌘N | New scan, after filing |
| ⌘+ / ⌘− | Enlarge or shrink the previews |
| ⌃⌘S / ⌥⌘I | Show or hide the sidebar / the inspector |

The window is at least 1100 × 640 points in size.

If you prefer the previous, simpler window, turn off "New design" under Settings → General. Your scans and settings stay the same; the shortcuts above, except Return, belong to the new design.

## Recognition modes

| Mode | What happens | Data leaves your Mac? | Cost |
| --- | --- | --- | --- |
| **Off** | The name is built from the scan date, the word "Scan" and a short ID. | No | Free |
| **Local** | Apple's on-device language model suggests the name. Requires macOS 27 with Apple Intelligence turned on. Accuracy is lower than with cloud models, so check names before filing. | No | Free |
| **Claude** | Scanned pages are sent to Anthropic's Claude API. This is the only mode that can split batches. | Yes | Roughly US$0.01 per document, using your own API key |

"Local" is the default. On a Mac that does not support it, the default is "Off". Claude is used only if you choose it; storing an API key does not switch it on. The main window always shows which mode is active.

## File names

A file name is built from these parts:

| Part | Meaning | Example |
| --- | --- | --- |
| Date | year, month, day | `26-11-14` |
| Type | kind of document | `IN` |
| Sender | who sent the document | `CityPower` |
| Title | short description | `Annual-statement` |
| ID | six random characters, so names never collide | `a3f9c2` |

The ID is always part of the name. Under Settings → File name you can choose:

- the order of the parts;

- a two- or four-digit year;

- whether date parts are joined with hyphens.

**Built-in types:**

| Type | English UI | German UI |
| --- | --- | --- |
| Letter | LT | BR |
| Invoice | IN | RE |
| Medical | MD | AZ |
| Unknown | UN | UB |

You can add up to three custom types with a short description, for example `TX` for "Everything from the tax office".

Amounts, account numbers and diagnoses never go into file names.

## Requirements

- A Mac with Apple silicon and macOS 14 or later. Local recognition needs macOS 27.

- A network scanner that supports eSCL over HTTPS, on the same network as the Mac.
  - The reference device is the Epson WF-2960 (flatbed and single-sided feeder).
  - Other eSCL scanners should work, because the app reads each scanner's capabilities from the device itself. They have not been tested.

- Optional: an [Anthropic API key](https://console.anthropic.com/) for recognition with Claude.

## Installation

Paper to me is a free community build. It is not notarized by Apple and not available in the App Store. You can also [build it yourself](#building-from-source).

1. Download `Paper-to-me-<version>-Community-macOS.zip` and the matching `.sha256` file from [GitHub Releases](https://github.com/Hank1210/paper-to-me/releases).
2. Check the download in Terminal, in the folder that contains both files:

   ```sh
   shasum -a 256 -c Paper-to-me-<version>-Community-macOS.zip.sha256
   ```

   Terminal must report `OK`. Do not install the app if the check fails.
3. Unpack the zip and move "Paper to me" into Applications.
4. Open the app. If macOS blocks it, see [If macOS does not open the app](#if-macos-does-not-open-the-app).

The setup assistant then walks you through four steps:
1. Choose the language and the scanner, then make a test scan. The scanner's certificate is pinned at this point.
2. Enter your Anthropic API key if you want to use Claude. You can skip this step.
3. Choose the storage folder. The default is `~/Documents/Paper-to-me`.
4. Set up file names and document types.

You can change everything later in Settings (⌘,).

There is no automatic updater. Changes are listed in [CHANGELOG.md](CHANGELOG.md).

### If macOS does not open the app

The first time you open the app, macOS usually shows this message:

> Apple could not verify "Paper to me" is free of malware that may harm your Mac or compromise your privacy.

This does not mean that malware was found. Apple has not checked the app because it is not notarized. To open it anyway:

1. Click "Done" in the message, not "Move to Trash".
2. Open System Settings → Privacy & Security and scroll down to "Security".
3. Next to the note about "Paper to me", click "Open Anyway" and confirm with your password or Touch ID.
4. If the message appears again, click "Open Anyway" there.

**Deutsch:** Beim ersten Öffnen erscheint meist diese Meldung:

> Apple konnte nicht überprüfen, ob „Paper to me“ frei von Schadsoftware ist, die deinen Mac beschädigen oder deine
> Privatsphäre verletzen kann.

Das bedeutet nicht, dass Schadsoftware gefunden wurde. Apple hat die App nur nicht geprüft, weil sie nicht notarisiert
ist. So öffnen Sie sie trotzdem:

1. Klicken Sie in der Meldung auf „Fertig“, nicht auf „In den Papierkorb legen“.
2. Öffnen Sie „Systemeinstellungen → Datenschutz & Sicherheit“ und scrollen Sie nach unten zu „Sicherheit“.
3. Klicken Sie neben dem Hinweis zu „Paper to me“ auf „Dennoch öffnen“ und bestätigen Sie mit Ihrem Passwort oder Touch ID.
4. Falls die Meldung noch einmal erscheint, klicken Sie dort auf „Dennoch öffnen“.

## Privacy and security

- **Scanner connection.** With an encrypted connection, the app talks only to the scanner whose self-signed certificate was pinned at the first contact (SHA-256 of the leaf certificate). Some scanners only offer an unencrypted connection.

- **API key.** The key is stored in the macOS Keychain, never in files or logs.

- **What is sent.** Documents are sent to Anthropic only for recognition with Claude, which requires an API key. "Local" sends nothing. "Off" sends nothing either. For a file that is already in your storage folder, you can choose Claude separately.

- **No data loss.** Existing files are never overwritten. Deleting always asks first and moves files to the Trash.

- **Diagnostic log.** The log at `~/Library/Logs/Paper-to-me/scanner.log` records requests and status codes. It never records document content.

Details are in [PRIVACY.md](PRIVACY.md).

## Troubleshooting

- **"Paper to me" cannot be opened.** The app is not notarized. See [If macOS does not open the app](#if-macos-does-not-open-the-app).

- **No scanner found.** Make sure the Mac is on the same network. Then enter the scanner's address by hand, for example `EPSON123456.local` or its IP address.

- **Scan pauses mid-batch.** Some scanners, including the WF-2960, pause for about two minutes during feeder scans. The app waits up to five minutes per page.

- **"Local" cannot be selected.** The app shows the reason next to the option, for example that macOS is too old, that Apple Intelligence is off, or that the model is still downloading.

- **Finding the log.** Settings → Scanner → "Show log in Finder".

## Building from source

The project is a Swift package without an Xcode project. It uses Swift and SwiftUI and has no third-party dependencies. The Claude Messages API is called directly via `URLSession`.

Code shared with [PDF to me](https://github.com/Hank1210/pdf-to-me) (localization, text recognition and the invisible text layer) lives in [DocKit](https://github.com/Hank1210/doc-kit), a separate Swift package under the MIT license. The window framework shared by all to-me apps lives in [ToMeKit](https://github.com/Hank1210/to-me-kit), also under the MIT license. The Swift Package Manager downloads both during the first build, so that build needs an internet connection.

```sh
cd PaperToMe
swift test                 # unit tests; live tests are skipped unless their environment variables are set
./build-app.sh             # builds "build/Paper to me.app" with an ad hoc signature
./make-release.sh          # runs the tests, builds the app, creates the release zip and its .sha256 file
```

| Path | Contents |
| --- | --- |
| `PaperToMe/Sources/ScanCore/` | All logic, covered by tests: eSCL client, PDF building, recognition, naming, filing |
| `PaperToMe/Sources/PaperToMeApp/` | SwiftUI user interface, kept thin |
| `PaperToMe/Support/` | Info.plist and app icon |

### Live tests

Live tests run against real hardware or APIs. They are skipped unless you set their environment variables:

| Variable | What it tests | Notes |
| --- | --- | --- |
| `LIVE_SCANNER_HOST=<host>` | Your scanner | Certificate and capabilities only; no scan is started |
| `LIVE_ANTHROPIC_KEY=<key>` | The Claude API | Synthetic documents only; costs a few cents |
| `LIVE_APPLE_MODEL=1` | Apple's on-device model | Free; works offline |

## Contributing

Issues and pull requests are welcome, especially:

- test reports from other eSCL scanners;

- translations.

Please keep the logic in `ScanCore` with tests, and keep the UI thin.

## License

[MIT](LICENSE)

# Privacy

Paper to me has no account, no analytics, no advertising, no telemetry and no server operated by the developers. Your
documents stay on your Mac unless you use content recognition with Claude.

## Network connections

The app connects only to these two places. It does not check for updates and does not send crash reports.

- **Your scanner.** The app finds scanners on your local network and talks to the one you choose. Most scanners use an
  encrypted connection with a self-signed certificate. The app stores the fingerprint of this certificate at the first
  contact and from then on refuses any other certificate. Some scanners only offer an unencrypted connection; then
  others on the same network could read the scanned pages.
- **Anthropic, only for Claude.** The app connects to `api.anthropic.com` when you check your API key and when content
  is recognized with Claude. Checking the key does not send any document.

The "to-me Family" menu looks for the other to-me apps only on your Mac. If one is missing, "Learn More" opens its page on
GitHub in your default browser, and only when you click it.

## Content recognition

You choose how the app recognizes the type, sender, title and date of a document:

- **Local (Apple).** Apple's model on your Mac does the work. Nothing is sent. This is the default if your Mac supports
  it.
- **Off.** Nothing is recognized automatically and nothing is sent. This is the default on other Macs. If you start
  recognition yourself, the app uses the local model.
- **Claude.** The pages are sent to Anthropic, using your own API key. While this mode is selected, each scan you finish
  is sent.

Claude is used only if you choose it. Storing an API key does not switch it on, and the app never switches to it on its
own. In the window for recognizing files that are already in your storage folder, you can choose Claude for a single
file, whatever the mode is.

If you used Claude with version 1.0.1 or earlier, it stays selected after the update.

### What is sent to Claude

- The pages of the scan as a PDF, including the recognized text. Pages you excluded are not sent. If you recognize a
  file that is already in your storage folder, the whole file is sent.
- The instructions for the recognition, including the document types you added yourself.
- Your API key, which identifies your Anthropic account.

A request can be sent again after an error or an incomplete answer. If you split or merge documents afterwards, the
affected pages are sent again to update the name. What Anthropic does with the data is governed by your agreement with
Anthropic; see their [commercial terms](https://www.anthropic.com/legal/commercial-terms) and
[privacy policy](https://www.anthropic.com/legal/privacy).

## Text recognition

Text recognition runs on your Mac with Apple's Vision framework, in every mode. The recognized text becomes an invisible
layer in the PDF so that you can search it.

## Your documents

- **Scans in progress.** Every page is stored on your Mac right away so that nothing is lost after a crash. The scan is
  deleted from there once all its documents are in your storage folder, or when you discard it.
- **Finished PDFs.** They are saved in the folder you choose. If content was recognized, the file name, the details
  inside the PDF and a Finder tag can contain the sender, title, type and date. Anyone who receives the file can read
  the name and the details.
- **Cloud folders.** If your storage folder is synced, for example with iCloud Drive, that service receives the PDFs.
- **Nothing is overwritten.** Files in your storage folder are deleted only after you confirm, and only to the Trash.

## Data stored on your Mac

| What | Where | Contents |
| --- | --- | --- |
| Open scans | `~/Library/Application Support/Paper-to-me/Auftraege/` | One folder per scan that is not finished: the pages, copies of added PDF files, the recognized text, and the suggested names and details. Deleted when all documents are saved or you discard the scan. |
| Finished PDFs | `~/Documents/Paper-to-me/` or the folder you choose | Your documents. |
| API key | macOS Keychain | Your Anthropic API key. You can remove it in the settings. Requests to Anthropic are not cached on disk. |
| Usage | `~/Library/Application Support/Paper-to-me/verbrauch.json` | The number of requests and tokens per month, for the cost display. No document content. |
| Diagnostic log | `~/Library/Logs/Paper-to-me/scanner.log` | Requests to the scanner with status codes, sizes and timings, and the number of pages recognized. No document content and no API key. From 2 MB, the file is renamed to `scanner.1.log` and replaces the older one. |
| Settings | managed by macOS | The name, address and certificate fingerprint of your scanner, your storage folder, the naming scheme, your own document types, and options such as language and design. |

Up to version 1.0.0, macOS could keep requests to Anthropic, including the API key and the pages sent, without
encryption in `~/Library/Caches/io.github.papertome.app/`. Later versions delete this cache when they start.

You can delete these files at any time while the app is not running. If you delete the open scans, their pages are lost.

## Sharing a log

If you report a problem, you can attach the diagnostic log. It is designed to contain no document content, but please
look at it before you share it.

Never attach personal documents to a public issue.

#!/bin/zsh
# Baut „Paper to me.app“ (ad hoc signiert) nach PaperToMe/build/.
# build ist ein Verweis auf build.noindex: Spotlight indiziert ihn nicht, sonst erscheint jeder Build in der App-Übersicht.
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p build.noindex
[[ -L build ]] || ln -s build.noindex build

swift build -c release --product PaperToMeApp

APP="build/Paper to me.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
# Sprachordner: Begründungen für Zugriffe; außerdem zeigt macOS Menüs und Dialoge dann in der Sprache der App (nach Neustart).
cp -R Support/de.lproj Support/en.lproj "$APP/Contents/Resources/"
cp "$(swift build -c release --show-bin-path)/PaperToMeApp" "$APP/Contents/MacOS/PaperToMeApp"
# Debug-Angaben entfernen: Sie enthalten Pfade aus dem Benutzerordner.
strip -S "$APP/Contents/MacOS/PaperToMeApp"
cp Support/PaperToMe-Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
xattr -cr "$APP"
codesign --force --sign - "$APP"

echo "Fertig: $PWD/$APP"

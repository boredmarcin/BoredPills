#!/bin/zsh
# Builds build/BoredPills.app (`--install` copies it to /Applications and launches it). Signs with the first "Apple Development" identity if there is one
# (keeps the Full Disk Access grant across rebuilds), otherwise ad-hoc. SIGN_ID overrides.
set -euo pipefail
unset CPATH LIBRARY_PATH
cd ${0:A:h}

swift build -c release
app=build/BoredPills.app
rm -rf $app
mkdir -p $app/Contents/{MacOS,Resources}
cp .build/release/BoredPills $app/Contents/MacOS/
cp Resources/Info.plist $app/Contents/
cp -R Resources/*.lproj $app/Contents/Resources/
cp Resources/AppIcon.icns $app/Contents/Resources/

sign_id=${SIGN_ID:-$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')}
codesign --force --options runtime --sign "${sign_id:--}" $app
echo "Built $app (signed: ${sign_id:-ad-hoc})"

if [[ ${1:-} == --install ]]; then
  pkill -x BoredPills || true
  rm -rf /Applications/BoredPills.app
  cp -R $app /Applications/
  open /Applications/BoredPills.app
  echo "Installed /Applications/BoredPills.app"
fi

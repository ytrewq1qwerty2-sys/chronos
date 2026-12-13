#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p output/ios
"${GODOT:-godot}" --headless --path Godot --export-release iOS
# Godot requires a team for export even when emitting just an Xcode project.
sed -i '' '/= UNSIGNED00;/d' output/ios/Chronos.xcodeproj/project.pbxproj
python3 - <<'PY'
import plistlib, pathlib
p = pathlib.Path('output/ios/Chronos/Chronos-Info.plist')
data = plistlib.loads(p.read_bytes())
for key in ["NSCameraUsageDescription", "NSMicrophoneUsageDescription", "NSPhotoLibraryUsageDescription"]:
    if not data.get(key):
        data.pop(key, None)
for suffix in ['', '~ipad']:
    data['UISupportedInterfaceOrientations'+suffix] = ['UIInterfaceOrientation'+d for d in ['Portrait','LandscapeLeft','LandscapeRight']]
p.write_bytes(plistlib.dumps(data))
PY
xcodebuild -project output/ios/Chronos.xcodeproj -scheme Chronos -configuration Release -destination 'generic/platform=iOS' -derivedDataPath "$PWD/output/derived" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM='' build

#!/usr/bin/env bash
set -euo pipefail
if [[ -d /Applications/Xcode_27.2.app ]]; then
  export DEVELOPER_DIR=/Applications/Xcode_27.2.app/Contents/Developer
fi
xcodebuild -version
[[ "$(xcodebuild -version | head -1)" == "Xcode 27.2" ]]
[[ "$(xcrun --sdk iphonesimulator --show-sdk-version)" == 27.2 ]]
python3 -B ci/distribution.py
swift test
derived=$(mktemp -d)
for config in Debug Release; do
  echo "::group::Build $config"
  swift build -c "$(tr '[:upper:]' '[:lower:]' <<< "$config")"
  xcodebuild -project Examples/BasicExample/BasicExample.xcodeproj \
    -scheme BasicExample -configuration "$config" -quiet \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" build
  app="$derived/Build/Products/$config-iphonesimulator/BasicExample.app"
  min=$(plutil -extract MinimumOSVersion raw "$app/Info.plist")
  echo "BasicExample $config MinimumOSVersion=$min"
  [[ "$min" == 15.0 ]]
  echo "::endgroup::"
done

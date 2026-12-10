#!/bin/bash
# Add untrusted ad-hoc signatures with the team's unscoped App Group hints.
# AltStore extracts these and signs both bundles with the user's real profiles.
set -euo pipefail
app="$1"
output="$2"
extension="$app/PlugIns/KrispyWidgets.appex"
group="$(/usr/libexec/PlistBuddy -c 'Print :KrispyAppGroup' "$app/Info.plist")"
widget_group="$(/usr/libexec/PlistBuddy -c 'Print :KrispyAppGroup' "$extension/Info.plist")"
[[ "$group" =~ ^group\.[A-Za-z0-9.-]+$ && "$group" == "$widget_group" ]]
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
[[ "$output" == /* ]] || output="$PWD/$output"
mkdir -p "$tmp/Payload"
ditto "$app" "$tmp/Payload/Krispy.app"
package="$tmp/Payload/Krispy.app"
cat > "$tmp/app-groups.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>com.apple.security.application-groups</key>
  <array><string>$group</string></array>
</dict></plist>
PLIST
# ad-hoc code signatures here carry entitlements, but are not iPhone profiles.
for bundle in "$package/PlugIns/KrispyWidgets.appex" "$package"; do
  codesign --force --sign - --timestamp=none --entitlements "$tmp/app-groups.plist" "$bundle"
  codesign --display --entitlements - "$bundle" > "$tmp/embedded.plist"
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.application-groups:0' "$tmp/embedded.plist")" == "$group" ]]
done
codesign --verify --deep --strict "$package"
(cd "$tmp" && ditto -c -k --keepParent Payload "$output")

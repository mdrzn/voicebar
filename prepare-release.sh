#!/bin/bash
# Run on the maintainer Mac with the original VoiceBar signing key in Keychain.
set -euo pipefail
cd "$(dirname "$0")"
version=$(cat VERSION)
sdk=$(./sparkle.sh)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git archive HEAD | tar -x -C "$tmp"
swiftc "$tmp/Sessions.swift" "$tmp/Reply.swift" "$tmp/tests/main.swift" -o "$tmp/check-sessions"
"$tmp/check-sessions"
swiftc "$tmp/Ducking.swift" "$tmp/tests/duck.swift" -o "$tmp/check-duck"
"$tmp/check-duck"
swiftc "$tmp/Models.swift" "$tmp/tests/catalogChecks.swift" -o "$tmp/check-models"
"$tmp/check-models"
swiftc "$tmp/IdleRestart.swift" "$tmp/tests/idle.swift" -o "$tmp/check-idle"
"$tmp/check-idle"
[[ $(cat "$tmp/VERSION") == "$version" ]]
(cd "$tmp"; ./build.sh --universal)
mkdir "$tmp/feed"
cp "$tmp/VoiceBar.zip" "$tmp/feed/"
"$sdk/bin/generate_appcast" --account io.github.mdrzn.VoiceBar --maximum-deltas 0 \
  --download-url-prefix "https://github.com/mdrzn/voicebar/releases/download/v$version/" "$tmp/feed"
swift tests/verify-update.swift "$tmp/feed" "$tmp/VoiceBar.app"
out="dist/v$version"
mkdir -p "$out"
cp "$tmp/feed/"{VoiceBar.zip,appcast.xml} "$out/"
echo "Ready for GitHub Releases: $out"

#!/bin/bash
set -euo pipefail
target=$1
cache="$HOME/Library/Caches/io.github.mdrzn.VoiceBar/ptts-0.9.0"
mkdir -p "$cache"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fetch() {
  local name="ptts-0.9.0-$1-apple-darwin"
  local file="$cache/$name.tar.gz"
  if ! echo "$2  $file" | shasum -a 256 -c - >/dev/null 2>&1; then
    curl --retry 2 -fsSL "https://github.com/gradium-ai/xn-ptts/releases/download/v0.9.0/$name.tar.gz" -o "$tmp/$name.tar.gz"
    echo "$2  $tmp/$name.tar.gz" | shasum -a 256 -c -
    mv "$tmp/$name.tar.gz" "$file"
  fi
  tar -xzf "$file" -C "$tmp"
  cp "$tmp/$name/ptts" "$tmp/$1"
  for license in LICENSE-MIT LICENSE-APACHE;do cp "$tmp/$name/$license" "$target/Resources/ptts-$license";done
}
fetch aarch64 18acf6351ddee4c8aa91459a2844319276b2c619c1cd35cbd647920f0d34b01a
fetch x86_64 ecc81d6f3a5b5ef2427a2ddf7a3e08a2dc652944f07740fea9f6138578bd6d07
lipo -create "$tmp/aarch64" "$tmp/x86_64" -output "$target/MacOS/ptts"
codesign -fs - "$target/MacOS/ptts"

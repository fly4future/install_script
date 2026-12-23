#!/bin/bash

set -euo pipefail

# Installs the Geist and Geist Mono fonts system-wide. They aren't in the Ubuntu or Debian repositories, so they are downloaded from their GitHub releases.

version="1.8.1"
url="https://github.com/vercel/geist-font/releases/download/v$version/geist-font-v$version.zip"

# Install missing packages if needed
missing=()
command -v wget >/dev/null || missing+=(wget)
command -v unzip >/dev/null || missing+=(unzip)
command -v fc-cache >/dev/null || missing+=(fontconfig)
if [ "${#missing[@]}" -gt 0 ]; then
  sudo apt-get update
  sudo apt-get install -y "${missing[@]}"
fi

tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT

wget -q -O "$tmp_dir/geist.zip" "$url"
unzip -q "$tmp_dir/geist.zip" 'geist-font/Geist/ttf/*' 'geist-font/GeistMono/ttf/*' -d "$tmp_dir"

sudo mkdir -p /usr/share/fonts/truetype/geist /usr/share/fonts/truetype/geist-mono
sudo cp "$tmp_dir"/geist-font/Geist/ttf/*.ttf /usr/share/fonts/truetype/geist/
sudo cp "$tmp_dir"/geist-font/GeistMono/ttf/*.ttf /usr/share/fonts/truetype/geist-mono/
sudo fc-cache -f

fonts=$(fc-list)
if grep -q "/truetype/geist/" <<<"$fonts" && grep -q "/truetype/geist-mono/" <<<"$fonts"; then
  echo "Geist fonts $version installed."
else
  echo "The Geist fonts were copied, they are not detected. Something went wrong."
  exit 1
fi

exit 0

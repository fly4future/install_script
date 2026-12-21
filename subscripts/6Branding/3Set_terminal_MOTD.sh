#!/bin/bash

set -euo pipefail

script_dir="$(dirname "$(realpath "$0")")"

# Remove execute permission from the following MOTD scripts, so that they do not run and display their messages
[ -e /etc/update-motd.d/10-help-text ] && sudo chmod -x /etc/update-motd.d/10-help-text
[ -e /etc/update-motd.d/60-unminimize ] && sudo chmod -x /etc/update-motd.d/60-unminimize
[ -e /etc/update-motd.d/90-updates-available ] && sudo chmod -x /etc/update-motd.d/90-updates-available
[ -e /etc/update-motd.d/10-uname ] && sudo chmod -x /etc/update-motd.d/10-uname # Debian / Raspberry Pi OS

# Raspberry Pi OS also prints a static license notice from /etc/motd, keep a backup and empty it
if [ -s /etc/motd ] && grep -q "Debian GNU/Linux" /etc/motd; then
  [ -e /etc/motd.bak ] || sudo cp /etc/motd /etc/motd.bak
  sudo truncate -s 0 /etc/motd
fi

sudo cp "$script_dir/DISREGARD/10-fly4future" /etc/update-motd.d/10-fly4future
sudo chmod +x /etc/update-motd.d/10-fly4future

echo "Terminal MOTD has been set use Fly4Future branding."

exit 0

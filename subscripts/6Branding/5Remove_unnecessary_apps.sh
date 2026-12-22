#!/bin/bash

set -euo pipefail

packages=(
  chromium chromium-common chromium-l10n rpi-chromium-mods  # Firefox is the only browser
  thonny geany geany-common # Raspberry Pi IDEs
  gnome-initial-setup # Ubuntu welcome wizard at the first login
  gnome-clocks gnome-characters baobab seahorse gnome-logs # Ubuntu desktop apps
)

installed=()
for package in "${packages[@]}"; do
  if dpkg-query -W -f='${Status}' "$package" 2>/dev/null | grep -q "install ok installed"; then
    installed+=("$package")
  fi
done

if [ "${#installed[@]}" -eq 0 ]; then
  echo "None of the unnecessary apps are installed."
  exit 0
fi

if [[ "${NON_INTERACTIVE_MODE:-0}" -ne 1 ]]; then
  whiptail --title "Remove unnecessary apps" --yesno "These packages will be removed:\n\n${installed[*]}" 0 0 || exit 0
fi

sudo apt-get purge -y "${installed[@]}"
sudo apt-get autoremove --purge -y

echo "Removed: ${installed[*]}"
exit 0

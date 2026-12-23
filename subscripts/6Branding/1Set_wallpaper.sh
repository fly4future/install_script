#!/bin/bash

set -euo pipefail

script_dir="$(dirname "$(realpath "$0")")"
folder_path="$script_dir/DISREGARD/wallpapers"

if [[ "${NON_INTERACTIVE_MODE:-0}" -ne 1 ]]; then
  # Build options array
  options=()
  for file in "$folder_path"/*; do
    [ -f "$file" ] || continue
    filename=$(basename "$file")
    options+=("$filename" "")
  done

  wallpaper=$(whiptail \
    --title "Set Wallpaper" \
    --menu "Select wallpaper:" 0 0 0 \
    "${options[@]}" \
    3>&1 1>&2 2>&3) || {
    # User cancelled
    echo "Cancelled."
    exit 1
  }
else
  # Check if VAL_WALLPAPER_NAME is set
  if [[ -z "${VAL_WALLPAPER_NAME:-}" ]]; then
    echo "VAL_WALLPAPER_NAME is not set. Exiting"
    exit 1
  fi

  wallpaper=$VAL_WALLPAPER_NAME
fi

local_wallpaper_path="$folder_path/$wallpaper"            # The wallpaper path in the local subscripts folder

if [[ ! -f "$local_wallpaper_path" ]]; then
    echo "Path '$local_wallpaper_path' does not exist."
    exit 1
fi

sudo mkdir -p "/usr/share/backgrounds"                    # Ensure the system backgrounds folder exists
system_wallpaper_path="/usr/share/backgrounds/$wallpaper" # The wallpaper path in the system folder. Technically RPi uses a different directory for their defaults, but this one seem to be the most universal one.

# Copy the selected wallpaper to the system folder, so that it persists even after we delete the install script directory
sudo cp "$local_wallpaper_path" "$system_wallpaper_path"

# Raspberry Pi OS uses pcmanfm.
# The profile is called "default" on Trixie and "LXDE-pi" before
pcmanfm=0
for profile in default LXDE-pi; do
  pcmanfm_default_config="/etc/xdg/pcmanfm/$profile/desktop-items-0.conf"
  [[ -f "$pcmanfm_default_config" ]] || continue
  pcmanfm=1

  # pcmanfm keeps one file per monitor and falls back to desktop-items-0.conf and -1.conf, so create those too
  pcmanfm_user_dir="$HOME/.config/pcmanfm/$profile"
  mkdir -p "$pcmanfm_user_dir"
  for fallback in desktop-items-0.conf desktop-items-1.conf; do
    [[ -f "$pcmanfm_user_dir/$fallback" ]] || cp "$pcmanfm_default_config" "$pcmanfm_user_dir/$fallback"
  done

  # Every desktop-items file has a wallpaper= line, the default one too
  sed -i "s|^wallpaper=.*|wallpaper=$system_wallpaper_path|" "$pcmanfm_user_dir"/desktop-items-*.conf
done

if [[ "$pcmanfm" -eq 1 ]]; then
  echo "Wallpaper set, it will be shown after the next login."
else
  gsettings set org.gnome.desktop.background picture-uri "file://$system_wallpaper_path"      # Light mode
  gsettings set org.gnome.desktop.background picture-uri-dark "file://$system_wallpaper_path" # Dark mode
fi

exit 0

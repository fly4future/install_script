#!/bin/bash

set -euo pipefail

# Sets the hostname of the drone and its line in /etc/hosts.
# The default is UAV_NAME from ~/.bashrc if it is set, otherwise the current hostname.

TITLE="Set hostname"

current=$(hostname)
default=$(grep -m 1 "^export UAV_NAME=" ~/.bashrc 2>/dev/null | cut -d= -f2 | tr -d "\"'" || true)
default=${default:-$current}

ret_val=0
new_name=$(whiptail --title "$TITLE" --inputbox "Hostname of this drone. Shoule be the same as UAV_NAME (uav1, uav2, uav35 ...).\nCurrent hostname: $current" 0 0 "$default" 3>&1 1>&2 2>&3) || ret_val=$?
if [ $ret_val -eq 255 ]; then
  exit 1
elif [ $ret_val -eq 1 ]; then
  exit 0
fi

if ! [[ "$new_name" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]]; then
  whiptail --title "$TITLE" --msgbox "\"$new_name\" is not a valid hostname: use lowercase letters, digits and hyphens." 0 0
  exit 1
fi

sudo hostnamectl set-hostname "$new_name"

# Update /etc/hosts to reflect the new hostname
if grep -q "^127\.0\.1\.1\s" /etc/hosts; then
  sudo sed -i "s/^127\.0\.1\.1\s.*/127.0.1.1\t$new_name/" /etc/hosts
else
  echo -e "127.0.1.1\t$new_name" | sudo tee -a /etc/hosts >/dev/null
fi

clear
echo "Hostname set to $(hostname)."
exit 0

#!/bin/bash

set -euo pipefail

# Every drone flashed from the same image has the same SSH host keys, so one of them could pretend to be another. This gives the drone its own keys.

TITLE="Regenerate SSH host keys"

whiptail --title "$TITLE" --yesno "Create new SSH host keys for this drone?\n\nDo this once on every drone flashed from an image (such as the RoboFly), so it doesn't share its keys with the other drones.\n\nAfterwards, SSH on your computer warns that the key of the drone changed. Remove the old key there with: ssh-keygen -R <IP of the drone>" 0 0 || exit 0

sudo rm -f /etc/ssh/ssh_host_*
sudo ssh-keygen -A
sudo systemctl restart ssh

clear
echo "New SSH host keys created:"
for key in /etc/ssh/ssh_host_*_key.pub; do
  ssh-keygen -lf "$key"
done
exit 0

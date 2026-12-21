#!/bin/bash

set -euo pipefail

# No swap on Raspberry Pi, the swap file would be on the SD card
if grep -q "Raspberry Pi" /proc/device-tree/model >/dev/null 2>&1; then
    echo "Raspberry Pi detected, not setting up swap."
    exit 0
fi

sudo swapoff -a
sudo fallocate -l 16G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
free -m

exit 0

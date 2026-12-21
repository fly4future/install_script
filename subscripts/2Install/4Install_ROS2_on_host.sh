#!/bin/bash

set -euo pipefail

# ROS 2 Jazzy and the MRS packages are only built for Ubuntu 24.04
if [ "$(. /etc/os-release && echo "${UBUNTU_CODENAME:-}")" != "noble" ]; then
  echo "ROS 2 Jazzy can be installed on the host only on Ubuntu 24.04. On other systems use ROS in Docker."
  exit 1
fi

sudo apt-get -y install software-properties-common curl bash
curl https://ctu-mrs.github.io/ppa2-stable/add_ros_ppa.sh | bash
sudo apt-get -y install ros-jazzy-desktop-full ros-dev-tools

exit 0

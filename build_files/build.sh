#!/bin/bash
set -ouex pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

echo "Starting build process..."

# Copy system_files/ from the repo into the image root
echo "Copying system-files"
cp -avf "/ctx/system_files"/. /

echo "Setting up pacman and installing the base system..."
bash "$SCRIPT_DIR/01base.sh"

echo "Installing the desktop..."
bash "$SCRIPT_DIR/02desktop.sh"

echo "Installing packages..."
bash "$SCRIPT_DIR/03packages.sh"

echo "Enabling services..."
bash "$SCRIPT_DIR/04systemctl.sh"

echo "Generating the initramfs..."
bash "$SCRIPT_DIR/05initramfs.sh"

echo "Cleaning up..."
bash "$SCRIPT_DIR/06cleanup.sh"

echo "Build process completed."

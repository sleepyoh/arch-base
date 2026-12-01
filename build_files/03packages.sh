#!/bin/bash
set -ouex pipefail

# CLI tools
pacman -S --noconfirm \
    fastfetch

# Flatpak, for apps that aren't in the Arch repos
pacman -S --noconfirm \
    flatpak

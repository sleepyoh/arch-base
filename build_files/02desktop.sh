#!/bin/bash
set -ouex pipefail

# Audio. Installed before Plasma, so pipewire-jack (not jack2) provides "jack"
pacman -S --noconfirm \
    pipewire \
    pipewire-pulse \
    pipewire-alsa \
    pipewire-jack \
    wireplumber

# Minimal Plasma, hand-picked: shell, settings, terminal, file manager
pacman -S --noconfirm \
    plasma-desktop \
    plasma-login-manager \
    systemsettings \
    konsole \
    dolphin \
    kscreen \
    plasma-pa \
    plasma-nm \
    powerdevil \
    kde-gtk-config \
    breeze-gtk \
    xdg-desktop-portal-kde \
    kwallet-pam \
    polkit-kde-agent

# Network
pacman -S --noconfirm \
    networkmanager

# Graphics: Mesa with Vulkan for AMD and Intel, 64- and 32-bit.
# Video decoding (VA-API) is in mesa for AMD; Intel needs intel-media-driver.
pacman -S --noconfirm \
    mesa \
    vulkan-radeon \
    vulkan-intel \
    intel-media-driver \
    lib32-mesa \
    lib32-vulkan-radeon \
    lib32-vulkan-intel

# Fonts
pacman -S --noconfirm \
    noto-fonts \
    noto-fonts-emoji

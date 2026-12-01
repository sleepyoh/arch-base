#!/bin/bash
set -ouex pipefail

# Move pacman's state from /var to /usr/lib/sysimage. /var isn't part of the image,
# so the package database has to live in /usr with the rest of the OS (same as bootcrew).
grep "= */var" /etc/pacman.conf | sed "/= *\/var/s/.*=// ; s/ //" | \
    xargs -n1 sh -c 'mkdir -p "/usr/lib/sysimage/$(dirname $(echo $1 | sed "s@/var/@@"))" && mv -v "$1" "/usr/lib/sysimage/$(echo "$1" | sed "s@/var/@@")"' ''
sed -i -e "/= *\/var/ s/^#//" -e "s@= */var@= /usr/lib/sysimage@g" -e "/DownloadUser/d" /etc/pacman.conf

# The Arch container image skips man pages, docs and locales (NoExtract). Install them.
sed -i 's/^[[:space:]]*NoExtract/#&/' /etc/pacman.conf

# Enable multilib (32-bit libraries for Steam and games).
# The Arch container image's pacman.conf has no [multilib] section at all, so add it.
if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
    printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> /etc/pacman.conf
fi

# Reinstall glibc to get the locale files the container image left out
pacman -Syu --noconfirm glibc

# Base system: kernel, firmware, bootc runtime dependencies and filesystem tools
pacman -S --noconfirm \
    base \
    linux \
    linux-firmware \
    amd-ucode \
    intel-ucode \
    dracut \
    ostree \
    skopeo \
    podman \
    bubblewrap \
    btrfs-progs \
    e2fsprogs \
    xfsprogs \
    dosfstools \
    dbus \
    dbus-glib \
    glib2 \
    shadow \
    sudo \
    openssh

# openssh: in a VM, systemd-ssh-generator serves sshd over vsock (just run-vm, just ssh).
# sshd.service itself stays disabled, so nothing listens on the network.

# Locales (LANG is set in system_files/etc/locale.conf)
sed -i -e 's/^#\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
locale-gen

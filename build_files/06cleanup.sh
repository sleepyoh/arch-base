#!/bin/bash
set -ouex pipefail

# Clean package manager cache
pacman -Scc --noconfirm

# The Arch container image has its own copy of os-release in /etc, with a VERSION_ID from
# when that container image was built. Make it the usual symlink to the package's file.
# (Which build of this image is running: bootc status.)
ln -sf ../usr/lib/os-release /etc/os-release

# Timezone: UTC. Without /etc/localtime, systemd-firstboot asks for one on the console at
# first boot. Change it per machine in System Settings (or timedatectl).
ln -sf /usr/share/zoneinfo/UTC /etc/localtime

# Let wheel use sudo
install -Dm440 /dev/stdin /etc/sudoers.d/10-wheel <<'EOF'
%wheel ALL=(ALL:ALL) ALL
EOF

# New users get their home in /var/home (/home is a symlink to it)
sed -i 's|^HOME=.*|HOME=/var/home|' /etc/default/useradd

# systemd generates a unique machine-id on first boot. That first boot also runs
# systemd-firstboot, which asks for a root password on the console.
echo "uninitialized" > /etc/machine-id

# Filesystem layout for bootc (same as bootcrew): everything writable lives in /var,
# and the usual top-level directories are symlinks into it.
rm -rf /boot /home /root /usr/local /srv /opt /mnt /var \
    /usr/lib/sysimage/log /usr/lib/sysimage/cache/pacman/pkg
mkdir -p /sysroot /boot /usr/lib/ostree /var
ln -sT sysroot/ostree /ostree
ln -sT var/roothome /root
ln -sT var/srv /srv
ln -sT var/opt /opt
ln -sT var/mnt /mnt
ln -sT var/home /home
ln -sT ../var/usrlocal /usr/local

# Create those /var directories at boot
cat > /usr/lib/tmpfiles.d/bootc-base-dirs.conf <<'EOF'
d /var/opt 0755 root root -
d /var/home 0755 root root -
d /var/srv 0755 root root -
d /var/mnt 0755 root root -
d /var/usrlocal 0755 root root -
d /var/roothome 0700 root root -
d /run/media 0755 root root -
EOF

# composefs root, read-only sysroot
printf '[composefs]\nenabled = yes\n[sysroot]\nreadonly = true\n' > /usr/lib/ostree/prepare-root.conf

# Remove build leftovers in /run so "bootc container lint" doesn't warn about them.
# /run is empty at boot anyway; tmpfiles.d recreates what's needed.
# .containerenv and secrets are mounted by podman, so leave them.
find /run -mindepth 1 -maxdepth 1 ! -name .containerenv ! -name secrets -exec rm -rf {} +

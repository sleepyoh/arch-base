#!/usr/bin/bash
set -euox pipefail

# Enable services. Arch enables almost nothing by default, so everything needed is listed here.
systemctl enable plasmalogin.service
systemctl enable NetworkManager.service
systemctl enable systemd-timesyncd.service
systemctl enable podman.socket
systemctl enable fstrim.timer

# Kept from systemd's own defaults (90-systemd.preset):
systemctl enable systemd-resolved.service    # DNS for NetworkManager, same as Fedora
systemctl enable systemd-boot-update.service # keeps systemd-boot on the ESP up to date (bootc doesn't)
systemctl enable remote-fs.target            # network mounts at boot
systemctl enable reboot.target               # Ctrl+Alt+Del on the console
systemctl enable getty@.service              # text logins: tty1, and autovt@ for Ctrl+Alt+F2-F6
systemctl enable systemd-coredumpd.service   # records program crashes (coredumpctl)
systemctl enable systemd-pstore.service      # saves the kernel log after a kernel crash

# First boot: ask for a username and password on the console before the login screen starts
# (system_files/usr/libexec/first-user)
systemctl enable first-user.service

# On first boot, systemd applies preset files to every unit ("preset-all"). Arch never applies
# presets at package install, so without this, 90-systemd.preset would switch on networkd,
# homed and more on first boot. Write a preset that matches exactly what's enabled above,
# and disables everything else. Keep this last.
systemctl list-unit-files --state=enabled --no-legend | awk '{print "enable " $1}' \
    > /usr/lib/systemd/system-preset/00-arch.preset
echo 'disable *' >> /usr/lib/systemd/system-preset/00-arch.preset
cat /usr/lib/systemd/system-preset/00-arch.preset

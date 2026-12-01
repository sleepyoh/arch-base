# arch-base

A minimal Arch Linux [bootc](https://github.com/bootc-dev/bootc) image with a hand-picked KDE
Plasma desktop, meant as a starting point for your own image. Based on
[bootcrew](https://github.com/bootcrew/mono). Experimental.

Needs UEFI with Secure Boot off (systemd-boot is unsigned). Defaults: `en_US.UTF-8`, US keyboard,
UTC. On first boot, the console asks for a username and password; that user gets sudo, root
stays locked.

## Try it in a VM

```shell
just build && just disk-image && just run-vm   # or: just qcow2 for GNOME Boxes
```

## Install

Build a disk image the size of the target disk (on another disk), then `dd` it from a live USB.
The last argument is the image the system updates from with `bootc upgrade`.

```shell
just build
just install-image arch-base.img $(sudo blockdev --getsize64 /dev/<target>) \
    localhost/arch-base latest ghcr.io/<owner>/arch-base:latest
sudo dd if=arch-base.img of=/dev/<target> bs=4M oflag=direct status=progress   # full size, no conv=sparse
```

To update from a plain-HTTP registry on your network, uncomment it in
`system_files/etc/containers/registries.conf.d/50-local-registry.conf`.

You can't `bootc switch` or `rpm-ostree rebase` here from Fedora-based images (Silverblue,
Kinoite, Bazzite, Bluefin, Aurora…): they use the ostree backend and GRUB, this image uses
composefs and systemd-boot. Install fresh.

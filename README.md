# sixos-laptop

[![Test](https://github.com/MaezrFulldive/sixos-laptop/actions/workflows/test.yml/badge.svg)](https://github.com/MaezrFulldive/sixos-laptop/actions/workflows/test.yml)

The installer for [sixos-config](https://github.com/MaezrFulldive/sixos-config),
a Linux laptop without systemd.

**New here? Follow the
[user guide](https://github.com/MaezrFulldive/sixos-config/blob/main/docs/user-guide.md).**
It covers installing and everything after. This page has the details.

## Before you start

- It erases the whole disk. There is no dual boot and no disk encryption.
- You need a 64-bit PC with UEFI. Turn off Secure Boot.
- You need an internet connection; it downloads several GB.

## Install

1. Download `sixos-installer-x86_64-linux.iso` from
   [Releases](https://github.com/MaezrFulldive/sixos-laptop/releases), or
   build it with `nix-build -A iso`.
2. Write it to a USB stick. This erases the stick; find its name with `lsblk`:
   `sudo dd if=sixos-installer-x86_64-linux.iso of=/dev/sdX bs=4M status=progress oflag=sync`
3. Boot from it. The installer starts by itself.

It asks for your keyboard, Wi-Fi, configuration, disk, machine name, user
name, timezone and passwords. The answer in `[brackets]` is what you get if you
press Enter. Nothing on the disk changes until you type `erase`.

Then it partitions the disk, writes your answers to
`/etc/sixos/hosts/<name>.nix`, builds the system onto the disk and installs
GRUB. A few small programs are compiled, which takes some minutes.

**If it stops halfway,** run `sixos-setup` again and say yes to reusing the
disk. It continues with what it already has.

**Reinstalling** works the same way. It keeps `/home`, your passwords, your
Wi-Fi networks and everything already downloaded.

**From a NixOS USB stick** instead of ours:

```sh
nix-shell -p git
git clone https://github.com/MaezrFulldive/sixos-laptop.git
cd sixos-laptop
sudo ./scripts/install-on-live-usb
```

`--help` lists an option for every question.

## If it doesn't work

| problem | try |
| --- | --- |
| The firmware doesn't find the disk | Is Secure Boot off and UEFI on? |
| It stops at a `#` prompt early in the boot | The disk's driver is missing. Boot the USB stick again and install over it; the installer detects the driver |
| The screen stays blank, no login | `Ctrl+Alt+F2`, log in as root, then `tail /var/log/ly/current` |
| The login screen refuses the right password | Is the keyboard layout right? `keyboard-layout` is in your host file. Try `Ctrl+Alt+F2` and log in as root |
| You log in and are back at the login screen | `~/ly-session.log` says why. Often it's a mistake in `~/.config/mango/config.conf` |
| No Wi-Fi | `nmcli device`, then `dmesg \| grep -i firmware` |
| No sound | `wpctl status` should list your card. The host file needs the `sound` mixin, which is in `profiles.laptop` |
| It doesn't boot after an update | Choose "sixos (fallback)" in the boot menu |

## For developers

| | |
| --- | --- |
| `scripts/install-on-live-usb` | asks the questions |
| `installer/sixos-install.sh` | does the work: partitions, passwords, GRUB |
| `iso/` | the USB image |
| `tests/` | installs into a virtual machine, boots it and checks it |
| `config.json` | which sixos-config the tests use; updated weekly |

Run the tests with `nix-build tests -A all`. They need KVM.

To release: push a tag like `v0.1`. GitHub builds the image and drafts a
release. Try the image on a real laptop, then publish the draft.

## License

GPL-3.0 ([COPYING](COPYING)).

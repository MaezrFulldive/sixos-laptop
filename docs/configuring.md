# Configuring this machine

## Where things are

`/etc/sixos` is this machine's configuration, like NixOS's `/etc/nixos`.
It holds only what is yours:

| file | what's in it |
| --- | --- |
| `hosts/laptop.nix` | **this machine's settings**: user name, desktop or not, qutebrowser, extra programs, session programs, extra services. The installer wrote it; the file name is the host name. |
| `sixos-laptop.json` | which commit of [sixos-laptop](https://github.com/MaezrFulldive/sixos-laptop) builds them. That commit fixes everything else, the versions of sixos and nixpkgs included. `sixos-rebuild --update` moves it to the newest one. |
| `default.nix` | puts the two together, so `nix-build /etc/sixos -A hosts.laptop.configuration` builds the system |

It belongs to root: everyone can read it, changing it takes `doas`
(`doas vim ...`). It isn't a git repository; to keep a history of your
changes, make it one (`doas git -C /etc/sixos init`). `git log` and
`git diff` then work as you.

If you want them, it can also have `overlay.nix` and `roles/`
([multiple-machines.md](multiple-machines.md)), and `by-name/` for services
of your own ([services.md](services.md)).

Everything else is sixos-laptop itself, at the pinned commit. Your
settings are the arguments to its files:

| file in sixos-laptop | what's in it |
| --- | --- |
| `nix/laptop.nix` | the setup every machine shares: network, rescue tools, doas, PAM, kernel, the base services. Each setting in the host file is an argument at its top. |
| `nix/desktop.nix` | the desktop: mango's session, its programs and key bindings, qutebrowser |
| `by-name/` | its services: NetworkManager, the D-Bus system bus, ... |
| `pins.json` | which sixos and nixpkgs are used; updated weekly |
| `patches/sixos/` | the changes this setup makes to sixos |

To change one of those, clone sixos-laptop (say to `~/sixos-laptop`), edit
the clone, and build with it: `sixos-rebuild switch --source ~/sixos-laptop`.
To keep your changes, push them to a fork and put the fork's `url` (and
`branch`) into `sixos-laptop.json`. `--update` then follows the fork.

There is no channel and no `nixos-rebuild`. The system is whatever
`nix-build` builds from `/etc/sixos` (`sixos-rebuild` does that for you).

## Change something, then switch to it

```sh
doas vim /etc/sixos/hosts/laptop.nix
sixos-rebuild switch
```

`sixos-rebuild` builds the configuration of this machine (the host whose
name the machine has) from `/etc/sixos`, as your user, then asks `doas`
for the last step:

| | does | the same by hand |
| --- | --- | --- |
| `switch` | switch the running system (restarting only the services whose configuration changed), and boot it from now on | `doas ./result/bin/deploy` |
| `boot` | boot it from the next boot on; the running system is untouched | `doas ./result/bin/nextboot` |
| `test` | switch the running system only; a reboot goes back | `doas ./result/bin/activate` |
| `dry-activate` | show which services would start, stop or restart | `doas ./result/bin/dry-activate` |
| `build` | only build it (prints its store path) | `nix-build /etc/sixos -A hosts.laptop.configuration` |

Two options work with all of them. `--update` first moves the pin to the
newest sixos-laptop ([Updating](#updating)). `--source DIR` builds with the
sixos-laptop checkout in `DIR` instead of the pinned commit.

If a change breaks booting, pick **"sixos (fallback)"** in GRUB: it is the
system you booted before the last `switch`/`boot`.

If `switch` would restart ly (most changes to ly or its settings do), your
mango session ends. Use `boot` and reboot instead if you have work open.

## Programs

Add them to `extra-packages` in `/etc/sixos/hosts/laptop.nix`:

```nix
  extra-packages = pkgs: with pkgs; [ helix thunderbird mpv ];
```

`pkgs` is a current NixOS release (`nixos-26.05`). Search names on
<https://search.nixos.org/packages>. Programs end up in
`/run/current-system/sw/bin`, on everyone's `PATH`, as soon as
`sixos-rebuild switch` finishes, and in rofi if they have a `.desktop`
file. **The command isn't always the package's name**: helix is `hx`,
ripgrep is `rg`. To see what a package installed:
`ls $(nix-build /etc/sixos -A sources.desktop-pkgs.helix --no-out-link)/bin`.
Terminal programs (helix, htop) open in foot when started from rofi.

`nix-shell -p something` works too, for trying a program without installing
it. It uses this same nixpkgs only if you pass it:
`nix-shell -I nixpkgs=$(nix-instantiate --eval -E '(import /etc/sixos { }).sources.nixpkgs-desktop-path' | tr -d '"') -p mpv`.

**Unfree programs** (Steam, Discord ...) are refused until you allow them.
Take them from a copy of the same nixpkgs that allows them:

```nix
  extra-packages = pkgs:
    let unfree = import pkgs.path { localSystem = "x86_64-linux"; config.allowUnfree = true; };
    in [ unfree.discord ];
```

There is no home-manager. Your dotfiles are ordinary files in your home
directory.

## The desktop

`desktop = true` in the host file gives ly and mango, set up with the
programs mango's defaults are made for ([`nix/desktop.nix`](../nix/desktop.nix)):

| | | |
| --- | --- | --- |
| terminal | foot | `Alt+Return` |
| launcher | rofi | `Alt+Space` |
| screenshots | grim + slurp + wayfreeze, annotated in satty | `Print` (an area), `Shift+Print` (all, to the clipboard) |
| clipboard | wl-clipboard (`wl-copy`, `wl-paste`), wl-clip-persist, cliphist | `Super+V`: history |
| sound | PipeWire, WirePlumber, pipewire-pulse | volume keys; `wpctl status` |
| portals | xdg-desktop-portal with the wlr (screenshots, screen sharing) and gtk (file pickers) backends | |
| passwords for programs | gnome-keyring (it asks for a keyring password the first time a program stores one) | |
| brightness | brightnessctl | brightness keys |
| key and mouse events | wev | |

It also gives Firefox, the default browser (`firefox = false` leaves it
out). Firefox plays DRM-protected streams (Netflix, Spotify, Disney+ ...):
the first site that needs DRM shows a bar asking to enable it, and Firefox
then downloads Google's Widevine module by itself.

With `qutebrowser = true`, also qutebrowser (the default browser if
Firefox is left out), mpv and yt-dlp (videos), GStreamer and its plugins,
hunspell dictionaries (in qutebrowser: `:set spellcheck.languages
'["en-US"]'`), pdf.js (PDFs open in qutebrowser), xdg-utils and `certutil`.
qutebrowser can't play DRM-protected streams; YouTube and the like work.

mango reads `~/.config/mango/config.conf`, or `/etc/mango/config.conf` if you
don't have one. To customize it:

```sh
mkdir -p ~/.config/mango && cp /etc/mango/config.conf ~/.config/mango/
```

The copy ends with `source=/etc/mango/sixos.conf`: keep that line, it adds
the bindings and the clipboard programs above (and keeps them up to date).

Programs that should run for as long as you're logged in (a notification
daemon, a status bar) go in `session-commands`; sound is always started.
See [services.md](services.md#programs-that-run-with-your-session).

`desktop = false` leaves all of this out: the machine boots to a text login
on tty1, with the network and the rescue tools.

## Services

Services are started at boot by s6-rc. Every long-running service has a log
in `/var/log/<name>/current`.

| task | command |
| --- | --- |
| list running services | `doas s6-rc -a list` |
| list all services | `doas s6-rc-db list all` |
| start a service (and what it needs) | `doas s6-rc -u change NAME` |
| stop it (and what needs it) | `doas s6-rc -d change NAME` |
| restart a long-running one | `doas s6-svc -r /run/service/NAME` |
| is it running, since when | `doas s6-svstat /run/service/NAME` |
| read its log, with readable times | `s6-tai64nlocal < /var/log/NAME/current` |
| follow its log | `tail -f /var/log/NAME/current` |

A service that crashes is restarted automatically (about once a second). A
service that *fails to start* is reported once and left alone; s6-rc has no
"failed" state to look at later, so check the log.

To add services, see [services.md](services.md).

## Users and passwords

Users are defined in the configuration (yours by `username` in the host
file), the password hashes live only in `/etc/shadow`. To change a password:

```sh
HASH=$(mkpasswd -m sha512)                            # asks for the new password
doas sed -i "s|^me:[^:]*:|me:$HASH:|" /etc/shadow     # `root` instead of `me` for root
```

New users go in the host file's `extra-config` (`/etc/passwd` is generated
from the configuration), then get a line in `/etc/shadow`:

```nix
  extra-config = host: {
    users.alice.__assign = {
      uid = 1001;
      hashed-password = "x";        # "x": the hash is in /etc/shadow
      home-directory = "/home/alice";
      shell = "${host.pkgs.bashInteractive}/bin/bash";
      groups = [ "_video" "_input" "_audio" ];
    };
  };
```

and their home directory: `doas mkdir -m 700 /home/alice && doas chown 1001:1001 /home/alice`.

## Network and Wi-Fi

NetworkManager handles Wi-Fi and wired networks:

```sh
nmtui                         # a menu: connect, edit networks
nmcli device wifi list        # networks in range
nmcli device wifi connect "My Network" --ask
```

No `doas` needed. The networks you connect to are saved in
`/etc/NetworkManager/system-connections/` and survive updates and
reinstalls that reuse the disk. Wired networks are configured by DHCP as
soon as a cable is plugged in.

Settings for NetworkManager itself: `networkmanager-settings` in the host
file (e.g. `{ main.dns = "none"; }`, `{ device."wifi.scan-rand-mac-address" = "no"; }`),
or files in `/etc/NetworkManager/conf.d/`, which need no rebuild
(`doas s6-svc -r /run/service/networkmanager` after a change).

## Tools for when something is broken

Installed on every machine, desktop or not, so the system can be repaired
from its own console without a second computer: `vim`, `nano`, `git`,
`curl`, `wget`, `ssh`/`scp`, `rsync`, `w3m` (a text web browser, e.g. for a
captive portal), `nmtui`/`nmcli`/`iw`, `htop`, `tmux`, `lsblk`, `parted`,
`gdisk`, `mkfs.ext4`/`mkfs.fat`, `efibootmgr`, `lspci`, `lsusb`, `file`,
`tree`, `jq`, `rg`, `ncdu`, `lsof`, `unzip`, `xz`, `zstd`.

The console login on tty2 (tty1 without the desktop) works even when ly or
mango don't. If the last update broke something, pick
**"sixos (fallback)"** in GRUB.

## Files in /etc

`/etc/passwd`, `/etc/group`, `/etc/hosts`, `/etc/doas.conf` and
`/etc/profile` are links into `/run/current-system/etc/`, so they follow each
`switch`. The rest of `/etc` is ordinary files you may edit.

To have the configuration manage another file, add it to
`extra-configuration-links` from the host file's `extra-config`:

```nix
  extra-config = host: {
    extra-configuration-links."etc/foo.conf".__assign =
      host.pkgs.writeText "foo.conf" "...";
  };
```

It then appears in `/run/current-system/etc/`. Link it into `/etc` once
yourself (`doas ln -s /run/current-system/etc/foo.conf /etc/foo.conf`);
after that it follows every `switch`.

## Updating

```sh
sixos-rebuild switch --update     # the latest tested sixos and nixpkgs
```

`--update` asks sixos-laptop's repository for the newest commit of the
branch in `sixos-laptop.json` (`main`), builds with it, and saves it in
`sixos-laptop.json` before switching. `main` gets new pins only when the
VM test passed with them. It prints the old and the new commit. To go back,
put the old `rev` (and its `sha256`) back into `sixos-laptop.json`, or pick
"sixos (fallback)" in GRUB. `build --update` and `dry-activate --update`
only try the new commit and don't save it.

Your settings stay as they are. If a new sixos-laptop renames or drops a
setting, the build stops with an error naming it, and nothing is switched.

### Installed before `/etc/sixos` held only the settings?

Earlier installs copied all of sixos-laptop to `/etc/sixos`, with the
settings in `site/hosts/`. `sixos-rebuild` still builds that, but
`--update` doesn't work there. To change over:

```sh
doas git -C /etc/sixos pull     # a sixos-rebuild that knows `migrate`
sixos-rebuild switch
sixos-rebuild migrate           # keeps site/hosts/<host>.nix, pins the newest sixos-laptop
sixos-rebuild switch
```

`migrate` checks that your host file builds with the newest sixos-laptop
before it changes anything. It keeps the old copy as `/etc/sixos.old`.
Changes you made to the old copy outside `site/` (to `nix/laptop.nix`, say)
are not carried over: move them into the host file's `extra-config`, or
into a fork.

To free disk space: `doas nix-collect-garbage`. It never removes the
current or the fallback system.

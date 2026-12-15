# sixos-laptop: install sixos on a laptop (README.md).
#
# The machines' configuration is a separate repository, sixos-config
# (https://github.com/MaezrFulldive/sixos-config): hosts, mixins, services,
# pins.  The installer clones it to the new system's /etc/sixos.
#
#   nix-build -A installer       # the install script (scripts/install-on-live-usb builds it)
#   nix-build -A iso             # a live USB image that starts the installer (iso/)
#   nix-build tests -A all       # the automated tests (tests/default.nix)
#
# `config` is a checkout of sixos-config: by default the commit pinned in
# config.json, which the tests use; the installer passes the one it installs.
{ config ? import ./lib/pinned-config.nix }:

let
  cfg = import config { };
in
rec {
  inherit config;
  inherit (cfg) sources;
  installer = cfg.sources.desktop-pkgs.callPackage ./installer { };

  iso = (import (cfg.sources.nixpkgs-desktop-path + "/nixos/lib/eval-config.nix") {
    system = "x86_64-linux";
    modules = [ ./iso ];
    specialArgs = { inherit installer; };
  }).config.system.build.isoImage;
}

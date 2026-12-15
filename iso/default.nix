# The installer as a live USB image: NixOS's minimal one, which brings the
# hardware support, with scripts/install-on-live-usb started on tty1.
#
#   nix-build -A iso      # result/iso/*.iso
#
# It holds the installer, not the system: that is downloaded or built during
# the install, from the configuration you choose, so one image installs
# whatever sixos-config is then.  It also means that none of the programs
# that aren't free software (Claude Code, Discord, Septabee) are in the
# image, which is what lets it be given away.
{ config, lib, pkgs, modulesPath, installer, ... }:

let
  # what scripts/install-on-live-usb needs of this repository
  source = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [ ../scripts ../README.md ../COPYING ];
  };

  sixos-setup = pkgs.writeShellScriptBin "sixos-setup" ''
    # The configuration is cloned next to the script's repository, where you
    # can edit it and run this again.
    mkdir -p "$HOME/sixos-laptop/scripts"
    install -m 755 ${source}/scripts/install-on-live-usb "$HOME/sixos-laptop/scripts/"
    install -m 644 ${source}/README.md "$HOME/sixos-laptop/README.md"
    exec sudo --preserve-env=TERM \
      "$HOME/sixos-laptop/scripts/install-on-live-usb" --installer ${installer} "$@"
  '';
in
{
  imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix") ];

  environment.systemPackages = [ sixos-setup pkgs.git pkgs.vim pkgs.kbd ];

  # tty1 logs in by itself (the minimal image does that).  Only there, and
  # only once: leaving the installer leaves you in a shell.
  programs.bash.loginShellInit = ''
    if [ "$(tty)" = /dev/tty1 ] && [ -z "''${SIXOS_SETUP-}" ]; then
      export SIXOS_SETUP=1
      echo
      echo "This installs sixos on this computer.  It asks before it changes anything."
      read -r -p "Press Enter to start, or type s for a shell: " answer
      if [ "$answer" != s ]; then
        sixos-setup || true
      fi
      echo
      echo "To start the installer (again): sixos-setup"
    fi
  '';

  services.getty.helpLine = lib.mkForce ''
    The installer is on tty1 (Alt+F1).  In any shell: sixos-setup.
  '';

  # The installer is run over the network by nobody but you.
  services.openssh.enable = false;

  image.baseName = lib.mkForce "sixos-installer-x86_64-linux";
  isoImage.volumeID = "SIXOS_INSTALLER";
  isoImage.appendToMenuLabel = " (sixos installer)";
  system.stateVersion = config.system.nixos.release;
}

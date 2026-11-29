# Entry point.
#
#   nix-build -A hosts.laptop.configuration   # the system for your laptop
#   nix-build -A installer                    # the install script (run on the live USB)
#   nix-build tests -A all                    # the automated tests (see tests/default.nix)
#
# `config-dir` is a machine's configuration: a directory with hosts/<name>.nix
# and, optionally, overlay.nix, globals.nix, subnets.nix, tags.nix and
# by-name/.  Here it is ./site; on an installed machine it is /etc/sixos,
# whose default.nix (nix/etc-sixos.nix) calls this file with itself.
{ config-dir ? ./site }:

let
  sources = import ./nix/sources.nix;

  site = import sources.sixos-path {
    inherit (sources) nixpkgs-path;

    # sixos reads the site from ./nix/site, which takes the hosts and the
    # optional files from config-dir (so config-dir needs only hosts/)
    site-dir = ./nix/site;

    # The final type check refers to a `site` type that sixos's types/ does
    # not define, so it is turned off.
    check-types = false;

    # Services of our own, next to sixos's (docs/services.md), and the
    # configuration's own
    extra-by-name-dirs = [ ./by-name ]
      ++ (if builtins.pathExists (config-dir + "/by-name") then [ (config-dir + "/by-name") ] else [ ]);

    # Extra arguments available to every file under site/
    extra-auto-args = {
      inherit sources config-dir;
      laptop-host = import ./nix/laptop.nix;
    };
  };
in
{
  inherit sources site;
  inherit (site) hosts;   # lazy: building the installer doesn't evaluate the site
  installer = sources.desktop-pkgs.callPackage ./installer { };
}

# This machine's configuration (/etc/sixos): the settings in hosts/, built
# with the sixos-laptop commit pinned in sixos-laptop.json.
#
#   sixos-rebuild switch              build it and switch to it
#   sixos-rebuild switch --update     move the pin to the newest tested commit first
#   sixos-rebuild switch --source ~/sixos-laptop
#                                     build with a checkout of sixos-laptop instead
#
# Next to hosts/, this directory may have overlay.nix, globals.nix and
# by-name/ (sixos-laptop's docs/multiple-machines.md and docs/services.md).
{ sixos-laptop ?
    let pin = builtins.fromJSON (builtins.readFile ./sixos-laptop.json);
    in builtins.fetchTarball {
      name = "sixos-laptop";
      url = "${pin.url}/archive/${pin.rev}.tar.gz";
      inherit (pin) sha256;
    }
}:

import sixos-laptop { config-dir = ./.; }

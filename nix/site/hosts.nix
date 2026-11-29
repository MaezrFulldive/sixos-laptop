# The site sixos reads (default.nix): the machines are the files in
# <config-dir>/hosts/, each called with the same arguments sixos gives every
# file in a site (lib, infuse, laptop-host, sources, ...).
args@{ lib, config-dir, ... }:

let
  dir = config-dir + "/hosts";
in
lib.mapAttrs'
  (file: _: lib.nameValuePair (lib.removeSuffix ".nix" file) (import (dir + "/${file}") args))
  (lib.filterAttrs (file: type: type == "regular" && lib.hasSuffix ".nix" file)
    (builtins.readDir dir))

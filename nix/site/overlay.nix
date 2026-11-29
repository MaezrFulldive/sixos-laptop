# <config-dir>/overlay.nix if there is one (docs/multiple-machines.md), else [ ]
args@{ config-dir, ... }:

if builtins.pathExists (config-dir + "/overlay.nix")
then import (config-dir + "/overlay.nix") args
else [ ]

# <config-dir>/tags.nix if there is one (docs/multiple-machines.md), else { }
args@{ config-dir, ... }:

if builtins.pathExists (config-dir + "/tags.nix")
then import (config-dir + "/tags.nix") args
else { }

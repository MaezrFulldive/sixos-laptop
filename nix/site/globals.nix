# <config-dir>/globals.nix if there is one (docs/multiple-machines.md), else { }
args@{ config-dir, ... }:

if builtins.pathExists (config-dir + "/globals.nix")
then import (config-dir + "/globals.nix") args
else { }

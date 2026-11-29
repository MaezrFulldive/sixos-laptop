# <config-dir>/subnets.nix if there is one (docs/multiple-machines.md), else { }
args@{ config-dir, ... }:

if builtins.pathExists (config-dir + "/subnets.nix")
then import (config-dir + "/subnets.nix") args
else { }

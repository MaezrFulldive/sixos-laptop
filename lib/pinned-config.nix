# The sixos-config commit pinned in ../config.json: what the tests install,
# and what `nix-build -A installer` uses.  .github/workflows/update.yml moves
# it to the newest commit of sixos-config's main branch when the tests pass.
let
  pin = builtins.fromJSON (builtins.readFile ../config.json);
in
builtins.fetchTarball {
  name = "sixos-config";
  url = "${pin.url}/archive/${pin.rev}.tar.gz";
  inherit (pin) sha256;
}

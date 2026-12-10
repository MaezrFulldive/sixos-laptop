{ writeShellApplication
, coreutils
, util-linux
, parted
, dosfstools
, e2fsprogs
, openssl
, openssh
, grub2_efi
, efibootmgr
, nix
, gnugrep
, gnused
, gnutar
, findutils
}:

writeShellApplication {
  name = "sixos-install";
  runtimeInputs = [
    coreutils
    util-linux
    parted
    dosfstools
    e2fsprogs
    openssl
    openssh
    grub2_efi
    efibootmgr
    nix
    gnugrep
    gnused
    gnutar
    findutils
  ];
  text = builtins.readFile ./sixos-install.sh;
}

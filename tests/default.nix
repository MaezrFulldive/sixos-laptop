# Automated tests.  Run them all with:
#
#   nix-build tests -A all                                   # with the pinned sixos-config
#   nix-build tests -A all --arg config ~/sixos-config       # with a checkout of it
#
# (sixos-config's own CI runs them the second way, on every change to it.)
#
# 1. `install`: runs scripts/install-on-live-usb (the command README.md tells
#    you to run on the live USB) inside a throwaway VM, twice, with a git
#    clone of sixos-config as its configuration:
#      a. onto an empty virtual disk, answering every question with flags:
#         it erases the disk, writes a host file, adds a Wi-Fi network
#      b. again onto the same disk, reusing it (--keep), after adding a file
#         to /home and an old-style iwd Wi-Fi network: these must survive,
#         the iwd network must become a NetworkManager one, and the
#         passwords must be kept
#    The system is the prebuilt test system (building it needs the
#    network), so only the build step itself is skipped.
# 2. `boot`: boots that disk in QEMU with UEFI firmware, an NVMe drive and a
#    network card, like a laptop, and checks over the serial console that
#      - GRUB, the kernel, the initrd and s6 come up and print `login:`
#      - root and the user can log in with their passwords (/etc/shadow)
#      - doas asks for a password, accepts the right one, rejects a wrong one
#      - the services are up; NetworkManager configures the network card
#        by DHCP and knows both Wi-Fi networks
#      - logging in through ly (typed on the virtual keyboard) starts mango,
#        with sound, portals, the keyring, the clipboard history ...
#      - poweroff powers the machine off (rather than rebooting it)
#    It saves the serial log and a screenshot in its output.
# 3. `generated-host`: the host file the installer wrote in 1a evaluates.
# 4. `etc-sixos`: the /etc/sixos the installer wrote in 1b (a clone of
#    sixos-config, with hosts/testvm.nix) evaluates.
# 5. `iso`: the installer image builds (not part of `all`: it is big, and has
#    its own CI job).
# 6. `hosts`: every machine in sixos-config's hosts/ builds.
#
# The test machine is tests/hosts/testvm.nix: sixos-config's mixins with
# settings for the virtual hardware.
{ config ? (import ../. { }).config }:

let
  repo = import ../. { inherit config; };
  # the configuration's files, without .git and result links (a checkout
  # given with --arg config may have them)
  config-files =
    if builtins.isPath config then
      builtins.path {
        name = "sixos-config";
        path = config;
        filter = path: type:
          let base = baseNameOf path; in
          base != ".git" && !(type == "symlink" && builtins.match "result.*" base != null);
      }
    else config;
  # the configuration, with the test machines instead of its own hosts/
  test-config = import config { hosts-dir = ./hosts; };
  inherit (repo.sources) desktop-pkgs;
  pkgs = desktop-pkgs;
  inherit (pkgs) lib;

  host = test-config.hosts.testvm;
  system = host.configuration;
  # the same machine with one more program (tests/hosts/testvm-updated.nix)
  updated-system = test-config.hosts.testvm-updated.configuration;
  username = "tester";

  root-password = "sixosroot";
  user-password = "sixosuser";

  # nixpkgs' VM helper, with the modules the installer needs (FAT for the
  # ESP, and code pages for mounting it)
  vmTools = pkgs.vmTools.override {
    rootModules = [
      "virtio_pci" "virtio_mmio" "virtio_blk" "virtio_balloon" "virtio_rng"
      "ext4" "virtiofs" "crc32c"
      "vfat" "nls_cp437" "nls_iso8859_1"
    ];
  };

  install = vmTools.runInLinuxVM (pkgs.runCommand "sixos-test-install" {
    # what the NixOS live USB has
    nativeBuildInputs = with pkgs; [
      nix openssl bash gnutar util-linux gawk gnused gnugrep coreutils findutils git
    ];
    closure = pkgs.closureInfo { rootPaths = [ system updated-system repo.installer ]; };
    memSize = 2048;
    preVM = ''
      mkdir -p $out
      diskImage=$out/disk.qcow2
      ${pkgs.qemu_kvm}/bin/qemu-img create -f qcow2 $diskImage 16G
    '';
  } ''
    set -euxo pipefail
    # A Nix database for the store paths the VM can see, so that the
    # installer's `nix copy` works (the same trick nixpkgs' make-disk-image uses)
    export HOME=$TMPDIR
    export NIX_STATE_DIR=$TMPDIR/state
    nix-store --load-db < $closure/registration
    export NIX_CONFIG="substituters ="   # nothing to download from in the sandbox

    # sixos-laptop as it is cloned on the live USB, and sixos-config next to
    # it: a git clone with the test machine, as the installer finds it.  The
    # result link must not end up in /etc/sixos.
    R=$TMPDIR/sixos-laptop
    mkdir -p $R/scripts
    cp ${../scripts/install-on-live-usb} $R/scripts/install-on-live-usb
    C=$TMPDIR/sixos-config
    cp -r ${config-files} $C
    chmod -R u+w $C
    rm -rf $C/.git
    cp ${./hosts/testvm.nix} $C/hosts/testvm.nix
    git -C $C init -q -b main && git -C $C add -A . && \
      git -C $C -c user.name=test -c user.email=test@example.invalid commit -q -m stand-in
    git -C $C remote add origin https://example.invalid/sixos-config
    ln -s /nix/store/does-not-exist $C/result
    echo "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDummyKeyForTheAutomatedTestOnly test" > $TMPDIR/key.pub
    common="--yes --disk /dev/vda --no-nvram --config $C --installer ${repo.installer} --system ${system}"

    # a. a new install
    SIXOS_ROOT_PASSWORD_HASH=$(openssl passwd -6 -salt sixostest ${root-password}) \
    SIXOS_USER_PASSWORD_HASH=$(openssl passwd -6 -salt sixostest ${user-password}) \
    SIXOS_WIFI_PASSPHRASE=test-passphrase \
      bash $R/scripts/install-on-live-usb $common --erase \
        --host gen --user ${username} --desktop --firefox \
        --keyboard de --timezone Europe/Berlin \
        --wifi TestNet --ssh-key $TMPDIR/key.pub
    cp $C/hosts/gen.nix $out/gen.nix
    grep -q 'profiles.laptop' $out/gen.nix
    grep -q 'timezone = "Europe/Berlin";' $out/gen.nix
    grep -q 'keyboard-layout = "de";' $out/gen.nix
    # (the reinstall below starts from the configuration as it was)
    rm $C/hosts/gen.nix

    # what an older install would have left behind
    mount /dev/vda2 /mnt
    echo kept > /mnt/home/${username}/keep-me
    mkdir -p /mnt/etc/iwd/networks
    printf '[Security]\nPassphrase=old-passphrase\n' > /mnt/etc/iwd/networks/OldNet.psk
    umount /mnt

    # b. reinstall, reusing the disk (no password hashes given: they must
    # come from the first install)
    bash $R/scripts/install-on-live-usb $common --keep --keep-passwords \
      --host testvm --use-host-file --no-wifi

    # the reused disk
    mount /dev/vda2 /mnt
    test "$(cat /mnt/home/${username}/keep-me)" = kept
    test ! -e /mnt/etc/iwd
    grep -q '^psk=old-passphrase$' /mnt/etc/NetworkManager/system-connections/OldNet.nmconnection
    grep -q '^psk=test-passphrase$' /mnt/etc/NetworkManager/system-connections/TestNet.nmconnection
    # /etc/sixos: a clone of sixos-config, owned by root, at the commit the
    # installer had, fetching from the same place
    test "$(git -C /mnt/etc/sixos rev-parse HEAD)" = "$(git -C $C rev-parse HEAD)"
    test "$(git -C /mnt/etc/sixos remote get-url origin)" = https://example.invalid/sixos-config
    test -z "$(git -C /mnt/etc/sixos status --porcelain)"
    test "$(stat -c %U /mnt/etc/sixos/hosts/testvm.nix)" = root
    test "$(stat -c %U /mnt/etc/sixos/.git/HEAD)" = root
    test ! -e /mnt/etc/sixos/result && test ! -L /mnt/etc/sixos/result
    cp -r /mnt/etc/sixos $out/etc-sixos
    rm -rf $out/etc-sixos/.git
    # for the boot test's `deploy` of an updated configuration
    nix --extra-experimental-features nix-command copy --no-check-sigs --to /mnt ${updated-system}
    umount /mnt
    echo "### ok: the reinstall kept /home and the Wi-Fi networks"
  '');

  # The host file the installer wrote must evaluate.  (Evaluating it means
  # reading the install's output, i.e. import-from-derivation.)
  generated-site = pkgs.runCommand "sixos-test-generated-site" { } ''
    mkdir -p $out/hosts
    cp ${install}/gen.nix $out/hosts/gen.nix
  '';
  # sixos reads a site only from a path value; reading a file from the
  # build output first makes Nix build it (import-from-derivation)
  generated-site-path = builtins.seq
    (builtins.readFile "${generated-site}/hosts/gen.nix")
    (/. + builtins.unsafeDiscardStringContext "${generated-site}");
  generated-host = pkgs.writeText "sixos-test-generated-host-evaluates"
    (builtins.unsafeDiscardOutputDependency
      (import config { hosts-dir = generated-site-path + "/hosts"; }).hosts.gen.configuration.drvPath);

  # The installed /etc/sixos evaluates, and is the test machine
  etc-sixos = pkgs.writeText "sixos-test-etc-sixos-evaluates"
    (builtins.unsafeDiscardOutputDependency
      (import "${install}/etc-sixos" { }).hosts.testvm.configuration.drvPath);

  # every machine in sixos-config's hosts/
  hosts = pkgs.linkFarm "sixos-config-hosts"
    (lib.mapAttrs (name: host: host.configuration) (import config { }).hosts);

  boot = pkgs.runCommand "sixos-test-boot" {
    nativeBuildInputs = [ pkgs.qemu_kvm pkgs.python3 ];
    requiredSystemFeatures = [ "kvm" ];
    passthru = { inherit install system; };
  } ''
    mkdir -p $out
    qemu-img create -f qcow2 -F qcow2 -b ${install}/disk.qcow2 disk.qcow2
    python3 ${./boot-test.py} \
      --qemu ${pkgs.qemu_kvm}/bin/qemu-system-x86_64 \
      --ovmf ${pkgs.OVMF.fd}/FV/OVMF.fd \
      --disk disk.qcow2 \
      --out $out \
      --user ${username} \
      --uid ${toString host.users.${username}.uid} \
      --root-password ${root-password} \
      --user-password ${user-password} \
      --updated-system ${updated-system}
  '';

in
{
  inherit (repo) iso;
  inherit install boot system updated-system generated-host etc-sixos hosts;

  all = pkgs.linkFarm "sixos-laptop-tests" {
    inherit boot generated-host etc-sixos hosts;
  };
}

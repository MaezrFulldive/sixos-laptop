# The machine the automated test installs and boots in QEMU: much like a
# real laptop (sixos-config's profiles/laptop.nix), with settings for the
# virtual hardware.  It leaves out the big programs (the apps mixin) and adds
# fingerprint login (with no reader: the services and the PAM setup).  It also uses what the docs describe (a service from
# sixos-config's modules/, an inline mixin, session-commands), so the test
# checks those too.
{ mixins, ... }:

{
  settings = {
    username = "tester";
    root-disk-modules = [ "nvme" ];     # QEMU emulates an NVMe disk, like most laptops
    console = { device = "ttyS0"; baud = 115200; };   # serial port, read by the test

    # a session program of our own (sound is always started)
    session-commands = [ "sleep 100000" ];

    # the dotfiles mixin's ly look has vi mode, which starts in normal
    # mode; the test types the password straight away
    ly-settings = { vi_mode = false; };
  };

  mixins = with mixins; [
    base
    boot-uefi
    network
    rescue-tools
    desktop
    firefox
    qutebrowser
    syncthing
    dotfiles         # sixos-config's dotfiles/ (helix, foot, mango, mako), linked into ~/.config
    fingerprint      # the stock driver; the X280's is built with sixos-config's hosts

    # a service of our own (sixos-config: modules/ea/earlyoom)
    ({ host, ... }: {
      targets.earlyoom.__assign = host.services.earlyoom { };
    })
  ];
}

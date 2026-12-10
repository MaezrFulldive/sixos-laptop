# The machine the automated test installs and boots in QEMU: the same mixins
# as a real laptop (sixos-config's hosts/laptop.nix), with settings for the
# virtual hardware.  It also uses what the docs describe (a service from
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
  };

  mixins = with mixins; [
    base
    boot-uefi
    network
    rescue-tools
    desktop
    firefox
    qutebrowser

    # a service of our own (sixos-config: modules/ea/earlyoom)
    ({ host, ... }: {
      targets.earlyoom.__assign = host.services.earlyoom { };
    })
  ];
}

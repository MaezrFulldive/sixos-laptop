# The machine the automated test installs and boots in QEMU: what the
# installer gives somebody, sixos-config's profiles/laptop.nix, with settings
# for the virtual hardware.  (Fingerprint login has no reader here: the test
# covers its services and the PAM setup.)  It also uses what the docs describe (a service from
# sixos-config's modules/, an inline mixin, session-commands), so the test
# checks those too.
{ mixins, profiles, ... }:

{
  settings = {
    username = "tester";
    timezone = "Europe/Berlin";
    keyboard-layout = "de";
    root-disk-modules = [ "nvme" ];     # QEMU emulates an NVMe disk, like most laptops
    console = { device = "ttyS0"; baud = 115200; };   # serial port, read by the test

    # a session program of our own (sound is always started)
    session-commands = [ "sleep 100000" ];
  };

  mixins = profiles.laptop ++ (with mixins; [
    firefox

    # a service of our own (sixos-config: modules/ea/earlyoom)
    ({ host, ... }: {
      targets.earlyoom.__assign = host.services.earlyoom { };
    })
  ]);
}

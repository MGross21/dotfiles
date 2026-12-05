{
  config,
  lib,
  ...
}:
let
  busId = config.hardware.nvidia.prime.nvidiaBusId;
  hex = n: lib.fixedWidthString 2 "0" (lib.toLower (lib.toHexString (lib.toInt n)));
  pciDevice =
    bus:
    let
      p = lib.splitString ":" bus;
    in
    "/sys/bus/pci/devices/0000:${hex (lib.elemAt p 1)}:${hex (lib.elemAt p 2)}.${lib.elemAt p 3}";
in
lib.mkIf
  (
    config.desktop.shell.enable && lib.elem "nvidia" config.services.xserver.videoDrivers && busId != ""
  )
  {
    desktop.shell.environment.DOTFILES_SYSMON_DGPU = pciDevice busId;
  }

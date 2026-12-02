{ config, ... }:
{
  networking.networkmanager.enable = true;
  networking.modemmanager.enable = false;
  networking.networkmanager.wifi.scanRandMacAddress = false;

  services.bpftune.enable = true;

  services.tailscale = {
    enable = true;
    extraDaemonFlags = [ "--no-logs-no-support" ];
    extraSetFlags = [ "--operator=${config.user.name}" ];
  };
}

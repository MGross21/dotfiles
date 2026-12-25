{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.alerts;
  host = config.networking.hostName;

  notify = pkgs.writeShellApplication {
    name = "notify-failure";
    runtimeInputs = with pkgs; [
      coreutils
      curl
      systemd
    ];
    runtimeEnv = {
      ALERT_HOST = host;
      RELAY_URL = cfg.relayUrl;
      COOLDOWN = toString cfg.cooldown;
    };
    text = builtins.readFile ./notify-failure.sh;
  };

  relayHandler = pkgs.writeShellApplication {
    name = "alert-relay";
    runtimeInputs = with pkgs; [
      coreutils
      jq
    ];
    runtimeEnv.RELAY_COMMAND = cfg.relay.command;
    text = builtins.readFile ./relay.sh;
  };
in
{
  options.alerts = {
    units = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "nginx"
        "nixos-upgrade"
      ];
      description = "Units that send an alert to {option}`alerts.relayHost` when they fail.";
    };
    cooldown = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 1800;
      description = "Seconds to suppress repeat alerts for the same unit.";
    };
    relayHost = lib.mkOption {
      type = lib.types.str;
      default = "dell";
      description = "Tailnet host that delivers alerts.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 8182;
      readOnly = true;
      description = "Tailnet port the relay host listens on for alerts.";
    };
    relayUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://${cfg.relayHost}.${config.tailnet}:${toString cfg.port}/";
      defaultText = lib.literalMD "{option}`alerts.port` on {option}`alerts.relayHost`";
      readOnly = true;
      description = "Endpoint that accepts alerts as plain text or as JSON with a `text` field.";
    };
    relay = {
      enable = lib.mkEnableOption "delivering tailnet alerts with {option}`alerts.relay.command`";
      command = lib.mkOption {
        type = lib.types.str;
        description = "Command that delivers the alert text read from stdin.";
      };
      user = lib.mkOption {
        type = lib.types.str;
        example = "alerts";
        description = "User {option}`alerts.relay.command` runs as.";
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (cfg.units != [ ]) {
      systemd.services =
        lib.genAttrs cfg.units (_: {
          onFailure = [ "notify-failure@%n.service" ];
        })
        // {
          "notify-failure@" = {
            description = "Send %i failure alert";
            serviceConfig = {
              Type = "oneshot";
              ExecStart = "${lib.getExe notify} %i";
              DynamicUser = true;
              StateDirectory = "notify-failure/%i";
              SupplementaryGroups = [ "systemd-journal" ];
            };
          };
        };
    })

    (lib.mkIf cfg.relay.enable {
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ cfg.port ];

      systemd.sockets.alert-relay = {
        wantedBy = [ "sockets.target" ];
        listenStreams = [ (toString cfg.port) ];
        socketConfig.Accept = true;
      };

      systemd.services."alert-relay@".serviceConfig = {
        ExecStart = lib.getExe relayHandler;
        User = cfg.relay.user;
        StandardInput = "socket";
        StandardOutput = "socket";
        StandardError = "journal";
      };
    })
  ];
}

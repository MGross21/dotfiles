{ config, lib, ... }:
let
  cfg = config.rex;
in
{
  options.rex = {
    enable = lib.mkEnableOption "a persistent Rex server reachable over the tailnet";
    nodeName = lib.mkOption {
      type = lib.types.str;
      default = "${config.networking.hostName}-rex";
      defaultText = lib.literalExpression ''"''${config.networking.hostName}-rex"'';
      description = "Tailnet machine name of the Rex server.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.${config.user.name}.linger = true;

    home-manager.sharedModules = [
      (
        { config, lib, ... }:
        {
          services.rex = {
            enable = true;
            tailscale = {
              enable = true;
              hostname = cfg.nodeName;
            };
          };

          home.activation.rexAgentSkill = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
            run ${lib.getExe config.services.rex.package} skill setup --agent claude --agent codex \
              || warnEcho "rex: agent skill setup failed"
          '';
        }
      )
    ];
  };
}

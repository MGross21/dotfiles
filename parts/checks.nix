{ lib, self, ... }:
{
  perSystem =
    {
      pkgs,
      system,
      self',
      ...
    }:
    let
      hosts = lib.filterAttrs (
        _: c: c.pkgs.stdenv.hostPlatform.system == system
      ) self.nixosConfigurations;
    in
    {
      checks = lib.mkMerge [
        (lib.mkIf (system == "x86_64-linux") {
          llm-pool = pkgs.testers.runNixOSTest ../tests/llm-pool.nix;
          inherit (self'.packages) docs;
        })
        (lib.mapAttrs' (
          name: c:
          lib.nameValuePair "system-checks-${name}" (
            pkgs.linkFarmFromDrvs "system-checks-${name}" c.config.system.checks
          )
        ) hosts)
      ];
    };
}

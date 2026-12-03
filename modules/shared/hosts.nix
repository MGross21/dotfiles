{ config, lib, ... }:
let
  tailnet = "taile4fc1e.ts.net";
in
{
  options = {
    hosts = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            hostKey = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "ssh-ed25519 AAAA...";
              description = "Host public key pinned in known_hosts.";
            };
            userKeys = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              example = [ "ssh-ed25519 AAAA... user@laptop" ];
              description = "User public keys authorized to log in.";
            };
            mac = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "00:00:5e:00:53:01";
              description = "Wired NIC MAC address for Wake-on-LAN.";
            };
            gpuMetrics = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Export NVIDIA GPU metrics to Prometheus.";
            };
          };
        }
      );
      default = { };
      description = "Known machines, keyed by hostname.";
    };

    tailnet = lib.mkOption {
      type = lib.types.str;
      default = tailnet;
      readOnly = true;
      description = "Tailscale MagicDNS suffix.";
    };

    sshKnownHosts = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      readOnly = true;
      description = "{option}`programs.ssh.knownHosts` entries for every {option}`hosts` entry with a `hostKey`, under its bare and tailnet names.";
    };
  };

  config = {
    hosts = {
      dell.hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMafvTWRzaRsCYklqRwx7LsjZlo+o2YdW9GJe7OUBLEE";
      msi = {
        hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINTp/wmRjY21qX9p1IwNhHZlKuMY/l0Bu3G66omK2rda";
        userKeys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOLGtw+U+bs3PlGQdtPohB+/ciRvZ3U+eZlzsEYIh7Ga" ];
      };
      pc = {
        hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAGf67qegk4FRDWRntylJsTg1D1Z/dWL6B78HgZY1DWq";
        mac = "ec:75:0c:83:40:36";
        gpuMetrics = true;
      };
    };

    sshKnownHosts = lib.mapAttrs (name: h: {
      hostNames = [
        name
        "${name}.${tailnet}"
      ];
      publicKey = h.hostKey;
    }) (lib.filterAttrs (_: h: h.hostKey != null) config.hosts);
  };
}

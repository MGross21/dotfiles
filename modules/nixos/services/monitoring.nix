{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.monitoring;
  gpu = config.hosts.${config.networking.hostName}.gpuMetrics or false;
  exporters = config.services.prometheus.exporters;
  inherit (config.services.prometheus) alertmanager;
  grafana = config.services.grafana.settings.server;
  grafanaDir = config.services.grafana.dataDir;

  dashboards = pkgs.linkFarm "grafana-dashboards" [
    {
      name = "node.json";
      path = pkgs.fetchurl {
        url = "https://grafana.com/api/dashboards/1860/revisions/46/download";
        hash = "sha256-5Y3cXcU11MkB+U2pZIvD49Wue2946Y4YW86LKJlhzqM=";
      };
    }
    {
      name = "nvidia-gpu.json";
      path = pkgs.fetchurl {
        url = "https://grafana.com/api/dashboards/14574/revisions/18/download";
        hash = "sha256-tuvm63s/svcc15DikhT94M5exnscMfQCehbqOBX7GGk=";
      };
    }
  ];

  scrape = job: port: names: {
    job_name = job;
    static_configs = map (name: {
      targets = [ "${name}.${config.tailnet}:${toString port}" ];
      labels.instance = name;
    }) names;
  };

  disks = ''{fstype!~"tmpfs|ramfs|overlay|squashfs|iso9660"}'';
  rule = alert: for: expr: summary: {
    inherit alert for expr;
    annotations = { inherit summary; };
  };
  rules = {
    groups = [
      {
        name = "hosts";
        rules = [
          (rule "DiskLow" "15m"
            "node_filesystem_avail_bytes${disks} / node_filesystem_size_bytes${disks} < 0.1"
            "{{ $labels.mountpoint }} has {{ $value | humanizePercentage }} free"
          )
          (rule "DiskFilling" "1h"
            "predict_linear(node_filesystem_avail_bytes${disks}[6h], 86400) < 0 and node_filesystem_avail_bytes${disks} / node_filesystem_size_bytes${disks} < 0.25"
            "{{ $labels.mountpoint }} fills up within a day"
          )
          (rule "InodesLow" "15m"
            "node_filesystem_files_free${disks} / (node_filesystem_files${disks} > 0) < 0.1"
            "{{ $labels.mountpoint }} has {{ $value | humanizePercentage }} inodes free"
          )
          (rule "MemoryLow" "15m" "node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes < 0.05"
            "{{ $value | humanizePercentage }} memory available"
          )
          (rule "Overheating" "10m" "max by (instance) (node_hwmon_temp_celsius) > 95" "{{ $value }}°C")
          (rule "UnitFailed" "5m" ''node_systemd_unit_state{state="failed"} == 1''
            "{{ $labels.name }} failed"
          )
          # Workstations sleep, so an unreachable node exporter is not an alert.
          (rule "ServiceDown" "15m" ''up{job="llama-cpp"} == 0'' "{{ $labels.job }} is unreachable")
        ];
      }
    ];
  };

  grafanaSecrets = pkgs.writeShellApplication {
    name = "grafana-secrets";
    inheritPath = false;
    runtimeInputs = [ pkgs.openssl ];
    text = ''
      umask 077
      for f in secret_key admin_password; do
        [ -s ${grafanaDir}/$f ] || openssl rand -hex 32 > ${grafanaDir}/$f
      done
    '';
  };
in
{
  options.monitoring = {
    server.enable = lib.mkEnableOption "Prometheus and Grafana for every host in {option}`hosts`";
  };

  config = lib.mkMerge [
    {
      services.prometheus.exporters = {
        node = {
          enable = true;
          enabledCollectors = [ "systemd" ];
        };
        nvidia-gpu.enable = gpu;
      };

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
        exporters.node.port
      ]
      ++ lib.optional gpu exporters.nvidia-gpu.port;
    }

    (lib.mkIf cfg.server.enable {
      services.prometheus = {
        enable = true;
        listenAddress = "127.0.0.1";
        retentionTime = "90d";
        globalConfig.scrape_interval = "30s";
        rules = [ (builtins.toJSON rules) ];
        alertmanagers = [
          { static_configs = [ { targets = [ "127.0.0.1:${toString alertmanager.port}" ]; } ]; }
        ];
        alertmanager = {
          enable = true;
          listenAddress = "127.0.0.1";
          extraFlags = [ "--cluster.listen-address=" ]; # no peers
          configuration = {
            route = {
              receiver = "relay";
              group_by = [
                "alertname"
                "instance"
              ];
              repeat_interval = "24h";
            };
            receivers = [
              {
                name = "relay";
                webhook_configs = [
                  {
                    url = config.alerts.relayUrl;
                    max_alerts = 10;
                    payload.text = "{{ range .Alerts }}**{{ .Labels.instance }}**: {{ .Labels.alertname }} {{ .Status }}: {{ .Annotations.summary }}\n{{ end }}";
                  }
                ];
              }
            ];
          };
        };
        scrapeConfigs = [
          (scrape "node" exporters.node.port (lib.attrNames config.hosts))
          (scrape "nvidia-gpu" exporters.nvidia-gpu.port (
            lib.attrNames (lib.filterAttrs (_: h: h.gpuMetrics) config.hosts)
          ))
        ]
        ++ lib.optional config.llm.enable {
          job_name = "llama-cpp";
          static_configs = [
            {
              targets = [ "127.0.0.1:${toString config.llm.port}" ];
              labels.instance = config.networking.hostName;
            }
          ];
        };
      };

      services.grafana = {
        enable = true;
        settings = {
          server = {
            http_addr = "0.0.0.0";
            http_port = 3000;
            domain = "${config.networking.hostName}.${config.tailnet}";
          };
          security = {
            secret_key = "$__file{${grafanaDir}/secret_key}";
            admin_password = "$__file{${grafanaDir}/admin_password}";
          };
          "auth.anonymous" = {
            enabled = true;
            org_role = "Viewer";
          };
          analytics = {
            reporting_enabled = false;
            check_for_updates = false;
          };
        };
        provision = {
          enable = true;
          datasources.settings.datasources = [
            {
              name = "Prometheus";
              type = "prometheus";
              url = "http://127.0.0.1:${toString config.services.prometheus.port}";
              isDefault = true;
            }
          ];
          dashboards.settings.providers = [
            {
              name = "default";
              options.path = dashboards;
            }
          ];
        };
      };

      systemd.services.grafana.serviceConfig.ExecStartPre = lib.mkBefore [ (lib.getExe grafanaSecrets) ];

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ grafana.http_port ];

      alerts.units = [
        "prometheus"
        "alertmanager"
        "grafana"
      ];
    })
  ];
}

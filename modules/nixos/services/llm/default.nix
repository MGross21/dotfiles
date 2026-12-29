{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.llm;
  modelFile = "Inkling-2-Mini-UD-Q3_K_XL.gguf";
  modelUrl = "https://huggingface.co/unsloth/Inkling-2-Mini-GGUF/resolve/8078d149286eec7193795413b9e0643da6d11fa1/${modelFile}";
  modelSha256 = builtins.convertHash {
    hash = "sha256-4tA+jJKsIc/w4zCblfQN/SfRglGE8NK8Cdskl5cnNjk=";
    toHashFormat = "base16";
  };
  fetchModel = pkgs.writeShellApplication {
    name = "llm-fetch-model";
    inheritPath = false;
    runtimeInputs = with pkgs; [
      coreutils
      curl
    ];
    runtimeEnv = {
      MODEL_URL = modelUrl;
      MODEL_SHA256 = modelSha256;
    };
    text = builtins.readFile ./fetch-model.sh;
  };
  fetchModelTo = dir: "${lib.getExe fetchModel} ${dir}/${modelFile}";

  # Backport of nixpkgs fee8ad71f; drop once it reaches nixos-unstable.
  shadercSources = pkgs.runCommand "llama-cpp-shaderc-sources" { } ''
    cp -r --no-preserve=mode ${pkgs.shaderc.src} $out
    ln -s ${pkgs.glslang.src} $out/third_party/glslang
    ln -s ${pkgs.spirv-tools.src} $out/third_party/spirv-tools
    ln -s ${pkgs.spirv-headers.src} $out/third_party/spirv-headers
  '';
  package =
    (pkgs.llama-cpp.override {
      cudaSupport = cfg.cuda;
      vulkanSupport = cfg.vulkan;
    }).overrideAttrs
      (
        old:
        lib.optionalAttrs cfg.vulkan {
          nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.python3 ];
          cmakeFlags = old.cmakeFlags ++ [
            (lib.cmakeFeature "GGML_VULKAN_SHADERC_SOURCE_DIR" shadercSources.outPath)
          ];
        }
      );
  serverSettings =
    dir:
    {
      model = "${dir}/${modelFile}";
      jinja = true;
      ctx-size = cfg.model.contextWindow;
      cache-reuse = 256;
      flash-attn = "on";
      parallel = 1;
      metrics = true;
    }
    // lib.optionalAttrs cfg.cpuExperts {
      n-gpu-layers = 99;
      n-cpu-moe = 99;
      no-op-offload = true;
    };

  systemctl = lib.getExe' pkgs.systemd "systemctl";
  lendUnit = "llama-swap.service";
  idleTicksBeforeSuspend = 30;

  guard = pkgs.writeShellApplication {
    name = "llm-guard";
    inheritPath = false;
    runtimeInputs = with pkgs; [
      coreutils
      curl
      gawk
      gnugrep
      jq
      systemd
    ];
    runtimeEnv = {
      LLM_PORT = cfg.port;
      IDLE_TICKS = idleTicksBeforeSuspend;
    };
    text = builtins.readFile ./guard.sh;
  };

  wakeSocket = "/run/llm-wake.sock";
  borrowMac = config.hosts.${cfg.borrowFrom}.mac or null;
  wake = pkgs.writeShellApplication {
    name = "wake-${toString cfg.borrowFrom}";
    inheritPath = false;
    runtimeInputs = [ pkgs.wakeonlan ];
    text = ''
      exec wakeonlan ${toString borrowMac} >/dev/null
    '';
  };
  wakeResponder = pkgs.writeShellApplication {
    name = "llm-wake-respond";
    inheritPath = false;
    text = ''
      while IFS= read -r line && [ -n "''${line%$'\r'}" ]; do :; done
      ${lib.getExe wake}
      printf 'HTTP/1.1 503 Service Unavailable\r\nContent-Length: 0\r\nConnection: close\r\n\r\n'
    '';
  };
in
{
  options.llm = {
    enable = lib.mkEnableOption "an always-on llama.cpp server for the shared local model";
    cuda = lib.mkEnableOption "CUDA offload";
    vulkan = lib.mkEnableOption "Vulkan offload";
    cpuExperts = lib.mkEnableOption "keeping MoE expert weights on the CPU and every other layer on the GPU";
    lend = lib.mkEnableOption "lending the GPU to tailnet peers on demand while the desktop user is idle";
    borrowFrom = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "desktop";
      description = "Tailnet host whose lent model is pooled with the local server on {option}`llm.proxyPort`; each request also sends it Wake-on-LAN.";
    };
    borrowAddress = lib.mkOption {
      type = lib.types.str;
      default = "${toString cfg.borrowFrom}.${config.tailnet}";
      defaultText = lib.literalExpression ''"''${config.llm.borrowFrom}.''${config.tailnet}"'';
      description = "Address of the {option}`llm.borrowFrom` host.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 8180;
      readOnly = true;
      description = "Port of the llama.cpp server.";
    };
    proxyPort = lib.mkOption {
      type = lib.types.port;
      default = 8181;
      readOnly = true;
      description = "Port of the proxy that pools the local server with {option}`llm.borrowFrom`.";
    };
    model = lib.mkOption {
      type = lib.types.attrs;
      readOnly = true;
      description = "Identifier, display name and context window of the served model.";
      default = {
        id = "inkling-2-mini";
        name = "Inkling 2 Mini";
        contextWindow = 32768;
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.vulkan {
      hardware.graphics.enable = true;
    })

    (lib.mkIf cfg.enable {
      alerts.units = [ "llama-cpp" ];

      services.llama-cpp = {
        enable = true;
        inherit package;
        settings = serverSettings "/var/lib/llama-cpp" // {
          inherit (cfg) port;
        };
      };

      systemd.services.llama-cpp = {
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        environment.MESA_SHADER_CACHE_DIR = "/var/cache/llama-cpp";
        serviceConfig = {
          ExecStartPre = [ (fetchModelTo "/var/lib/llama-cpp") ];
          TimeoutStartSec = "2h";
        };
      };
    })

    (lib.mkIf cfg.lend {
      alerts.units = [ "llama-swap" ];

      services.llama-swap = {
        enable = true;
        listenAddress = "0.0.0.0";
        inherit (cfg) port;
        settings = {
          healthCheckTimeout = 600;
          models.${cfg.model.id} = {
            cmd = "${lib.getExe' package "llama-server"} --port \${PORT} --no-webui ${
              lib.cli.toCommandLineShell (name: {
                option = "--${name}";
                sep = null;
                explicitBool = false;
              }) (serverSettings "/var/lib/llm")
            }";
            ttl = 900;
          };
        };
      };

      systemd.services.llama-swap = {
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        serviceConfig = {
          StateDirectory = "llm";
          ExecStartPre = [ (fetchModelTo "/var/lib/llm") ];
          TimeoutStartSec = "2h";
        };
      };

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ cfg.port ];

      systemd.services.llm-guard = {
        description = "Hold off sleep while a lent model is loaded; suspend once unused";
        bindsTo = [ lendUnit ];
        after = [ lendUnit ];
        wantedBy = [ lendUnit ];
        serviceConfig.ExecStart = lib.getExe guard;
      };

      security.polkit.extraConfig = ''
        polkit.addRule(function (action, subject) {
          if (action.id == "org.freedesktop.systemd1.manage-units" &&
              action.lookup("unit") == "${lendUnit}" &&
              (action.lookup("verb") == "start" || action.lookup("verb") == "stop") &&
              subject.user == "${config.user.name}") {
            return polkit.Result.YES;
          }
        });
      '';

      systemd.user.services.llm-yield = {
        description = "Withhold the GPU from tailnet peers during the desktop session";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${systemctl} --no-block stop ${lendUnit}";
          ExecStop = "${systemctl} --no-block start ${lendUnit}";
        };
      };

      desktop.idle.listeners = [
        {
          timeout = 300;
          on-timeout = "${systemctl} --no-block start ${lendUnit}";
          on-resume = "${systemctl} --no-block stop ${lendUnit}";
        }
      ];
    })

    (lib.mkIf (cfg.borrowFrom != null) {
      assertions = [
        {
          assertion = cfg.enable;
          message = "llm.borrowFrom pools with the local server; enable llm.enable too.";
        }
        {
          assertion = borrowMac != null;
          message = "llm.borrowFrom needs hosts.${cfg.borrowFrom}.mac for Wake-on-LAN.";
        }
      ];

      environment.systemPackages = [ wake ];
      alerts.units = [ "nginx" ];

      services.nginx = {
        enable = true;
        resolver.addresses = [ "100.100.100.100" ];
        upstreams.llm-pool = {
          servers = {
            "${cfg.borrowAddress}:${toString cfg.port}" = {
              resolve = true;
              max_conns = 1;
              max_fails = 1;
              fail_timeout = "30s";
            };
            "127.0.0.1:${toString cfg.port}".backup = true;
          };
          extraConfig = "zone llm-pool 64k;";
        };
        virtualHosts.llm-pool = {
          listen = [
            {
              addr = "127.0.0.1";
              port = cfg.proxyPort;
            }
          ];
          locations."/" = {
            proxyPass = "http://llm-pool";
            extraConfig = ''
              mirror /wake;
              mirror_request_body off;
              proxy_http_version 1.1;
              proxy_connect_timeout 3s;
              proxy_read_timeout 900s;
              proxy_send_timeout 900s;
              proxy_buffering off;
              proxy_next_upstream error timeout http_500 http_502 http_503 non_idempotent;
            '';
          };
          locations."= /wake" = {
            proxyPass = "http://unix:${wakeSocket}:";
            extraConfig = ''
              internal;
              proxy_pass_request_body off;
              proxy_set_header Content-Length "";
            '';
          };
        };
      };

      systemd.sockets.llm-wake = {
        wantedBy = [ "sockets.target" ];
        listenStreams = [ wakeSocket ];
        socketConfig = {
          Accept = true;
          SocketUser = config.services.nginx.user;
          SocketMode = "0600";
        };
      };

      systemd.services."llm-wake@".serviceConfig = {
        ExecStart = lib.getExe wakeResponder;
        StandardInput = "socket";
        StandardOutput = "socket";
        DynamicUser = true;
      };
    })
  ];
}

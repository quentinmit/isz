{ config, lib, pkgs, inputs, ...}:
{
  sops.secrets."hydra/tokens/workshop".owner = "hydra-queue-runner";
  sops.secrets."hydra/tokens/build-arm" = {
    owner = "hydra-queue-runner";
    sopsFile = ../build-arm/shared-secrets.yaml;
  };

  services.hydra = {
    enable = true;
    hydraURL = "https://hydra.isz.wtf";
    notificationSender = "hydra@isz.wtf";
    useSubstitutes = true;
    minimumDiskFree = 250; # GiB
    extraConfig = ''
      ws_endpoint = "wss://hydra.isz.wtf/ws"
      <hydra_notify>
        <prometheus>
          listen_address = 127.0.0.1
          port = 9199
        </prometheus>
      </hydra_notify>
      evaluator_max_memory_size = 12288
    '';
    evaluatorSettings.evaluator_max_memory_size = 12288;
    queueRunner.grpc.address = "[::]";
    ws.enable = true;
    ws.bind.unixSocket = "/run/hydra-ws.sock";
    queueRunner.settings.tokenPaths = lib.map (x: config.sops.secrets."hydra/tokens/${x}".path) [
      "workshop"
      "build-arm"
    ];
    queueRunner.package =
      (pkgs.hydra-queue-runner.override { withOtel = true; })
      .overrideAttrs (old: let
        patches = [
          ../nix/pkgs/hydra/otel.patch
        ];
        cargoHash = "sha256-adSw8fU9+n7+ZbgOyR2ayNiE9LNBtLRWn8LXqXP3blY=";
      in {
        patches = (old.patches or []) ++ patches;
        cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
          inherit (old)
            pname
            version
            src
          ;
          patches = (old.cargoDeps.patches or []) ++ patches;
          hash = cargoHash;
        };
        inherit cargoHash;
      });
    queueRunner.otel = {
      enable = true;
      endpoint = "https://greptimedb.isz.wtf/v1/otlp";
      protocol = "http/protobuf";
      serviceName = "hydra-queue-runner";
    };
  };
  sops.secrets."hydra/queue-runner/greptime_basic_auth" = {};
  sops.templates."hydra-queue-runner.env".content = ''
    OTEL_EXPORTER_OTLP_HEADERS=x-greptime-db-name=hydra,authorization=Basic ${config.sops.placeholder."hydra/queue-runner/greptime_basic_auth"}
    OTEL_EXPORTER_OTLP_TRACES_HEADERS=x-greptime-pipeline-name=greptime_trace_v2,x-greptime-db-name=hydra,authorization=Basic ${config.sops.placeholder."hydra/queue-runner/greptime_basic_auth"}
  '';
  systemd.services.hydra-queue-runner.serviceConfig.EnvironmentFile = [config.sops.templates."hydra-queue-runner.env".path];

  systemd.sockets.hydra-ws.socketConfig = {
    SocketUser = "nginx";
    SocketMode = "0600";
  };

  isz.hydra.builder.enable = true;

  # TODO: Consider collecting statsd info from Hydra
  isz.telegraf.prometheus.apps = {
    hydra-notify.url = "http://localhost:9199/metrics";
    hydra-queue-runner.url = "http://localhost:9198/metrics";
  };

  nix.settings.trusted-users = ["hydra" "hydra-evaluator" "hydra-queue-runner"];

  sops.secrets."nix/secret-key" = {};
  nix.settings.secret-key-files = [
    config.sops.secrets."nix/secret-key".path
  ];

  services.nginx = {
    upstreams.hydra.servers."localhost:${toString config.services.hydra.port}" = {};
    upstreams.hydra-ws.servers."unix:${config.services.hydra.ws.bind.unixSocket}" = {};
    virtualHosts."hydra.isz.wtf" = {
      forceSSL = true;
      enableACME = true;
      locations."/".proxyPass = "http://hydra";
      locations."/ws".proxyPass = "http://hydra-ws";
    };
  };
}

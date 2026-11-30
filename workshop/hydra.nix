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
    # evaluatorSettings.evaluator_max_memory_size = 8192;
    queueRunner.grpc.address = "[::]";
    ws.enable = true;
    ws.bind.unixSocket = "/run/hydra-ws.sock";
    queueRunner.settings.tokenPaths = lib.map (x: config.sops.secrets."hydra/tokens/${x}".path) [
      "workshop"
      "build-arm"
    ];
  };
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

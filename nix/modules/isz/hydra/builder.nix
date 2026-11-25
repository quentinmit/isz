{ config, lib, pkgs, inputs, ...}:
let
  cfg = config.isz.hydra.builder;
in {
  options.isz.hydra.builder = {
    enable = lib.mkEnableOption "Hydra builder";
    sopsFile = lib.mkOption {
      type = lib.types.path;
      default = config.sops.defaultSopsFile;
    };
  };
  # Remove unstable overrides when nixpkgs is 26.11
  imports = [
    "${inputs.unstable}/nixos/modules/services/continuous-integration/hydra/builder.nix"
  ];
  config = lib.mkIf cfg.enable {
    services.hydra-builder.package =
      assert (!lib.versionAtLeast pkgs.hydra.version "0-unstable-2026-11-03");
      (pkgs.unstable.hydra-builder.override { withOtel = true; })
      .overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace subprojects/crates/tracing/src/lib.rs \
            --replace-fail ".with_tonic()" ""
        '';
      });

    sops.secrets."hydra-builder/token" = {
      owner = "hydra-builder";
      key = "hydra/tokens/${config.networking.hostName}";
      inherit (cfg) sopsFile;
    };
    services.hydra-builder = {
      enable = true;
      settings.buildDirAvailThreshold = 25.0; # percent
      authorizationFile = config.sops.secrets."hydra-builder/token".path;
      queueRunnerAddr = "http://hydra.isz.wtf:50051";
      otel = {
        enable = true;
        endpoint = "https://greptimedb.isz.wtf/v1/otlp";
        protocol = "http/protobuf";
        extraEnv.OTEL_RESOURCE_ATTRIBUTES = lib.concatStringsSep "," (lib.mapAttrsToList (k: v: "${k}=${v}") {
          "host.name" = config.networking.fqdn;
          "host.arch" = pkgs.stdenv.hostPlatform.go.GOARCH;
        });
      };
    };
    sops.secrets."hydra/builder/greptime_basic_auth".sopsFile = cfg.sopsFile;
    sops.templates."hydra-builder.env".content = ''
      OTEL_EXPORTER_OTLP_HEADERS=x-greptime-db-name=hydra,authorization=Basic ${config.sops.placeholder."hydra/builder/greptime_basic_auth"}
      OTEL_EXPORTER_OTLP_TRACES_HEADERS=x-greptime-pipeline-name=greptime_trace_v2,x-greptime-db-name=hydra,authorization=Basic ${config.sops.placeholder."hydra/builder/greptime_basic_auth"}
    '';
    systemd.services.hydra-builder.serviceConfig.EnvironmentFile = [config.sops.templates."hydra-builder.env".path];
  };
}

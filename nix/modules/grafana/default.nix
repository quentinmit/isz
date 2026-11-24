{ config, pkgs, lib, ... }:
let
  dashboardFormat = pkgs.formats.json {};
  cfg = config.services.grafana;
in {
  imports = [
    ./typesV2.nix
  ];
  options = with lib; {
    services.grafana.dashboardsV2 = mkOption {
      type = with types; attrsOf config.services.grafana.kind.Dashboard;
      default = {};
    };
  };
  config = let
    dashboards = cfg.dashboardsV2;
  in lib.mkIf (dashboards != {}) {
    environment.etc."grafana/dashboards".source = pkgs.linkFarm "grafana-dashboards" (
      lib.mapAttrs' (name: d: lib.nameValuePair "${name}.json" (
        dashboardFormat.generate "${name}.json" d
      )) dashboards
    );
    services.grafana.provision.enable = true;
    services.grafana.provision.dashboards.settings.providers = [{
      options.path = "/etc/grafana/dashboards";
      options.updateIntervalSeconds = 15;
      options.foldersFromFilesStructure = true;
    }];
  };
}

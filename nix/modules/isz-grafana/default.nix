{ config, options, pkgs, lib, ... }:
with import ./lib.nix { inherit config pkgs lib; };
let
  cfg = config.isz.grafana;
in {
  imports = [
    ./V2.nix
    ./munin.nix
  ];
  options = with lib;
    let
      datasourceType = ((options.services.grafana.provision.datasources.type.getSubOptions []).settings.type.getSubOptions []).datasources.type.nestedTypes.elemType;
    in {
    isz.grafana.datasources = mkOption {
      type = types.attrsOf (types.submodule (datasourceType.getSubModules ++ [(
        { name, config, ... }: {
          config = {
            name = mkDefault name;
          };
        }
      )]));
      default = {};
    };
  };
  config = {
    services.grafana.provision.enable = lib.mkIf (cfg.datasources != {} || cfg.dashboards != {}) true;
    services.grafana.provision.datasources.settings.datasources = lib.mapAttrsToList (name: args: { inherit name; } // args) cfg.datasources;
  };
}

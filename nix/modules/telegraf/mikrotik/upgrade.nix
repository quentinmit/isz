{ lib, config, ... }:
let
  cfg = config.isz.telegraf.mikrotik.upgrade;
  interval = config.isz.telegraf.interval.mikrotik-upgrade;
in {
  options.isz.telegraf.mikrotik.upgrade = {
    routeros = lib.mkOption {
      type = lib.types.listOf (lib.types.submodule {
        options = {
          major = lib.mkOption {
            type = lib.types.int;
          };
          channel = lib.mkOption {
            type = lib.types.enum [
              "long-term"
              "stable"
              "testing"
              "development"
            ];
            default = "stable";
          };
        };
      });
      default = [];
    };
    swos.models = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
    };
  };
  config = {
    isz.telegraf.interval.mikrotik-upgrade = lib.mkOptionDefault "30m";
    services.telegraf.extraConfig = lib.mkMerge [
      (lib.mkIf (cfg.routeros != []) {
        inputs.http = lib.map (version: {
          alias = "mikrotik_upgrade_routeros_${toString version.major}_${version.channel}";
          name_override = "mikrotik-upgrade-routeros";
          inherit interval;
          tags = {
            major = toString version.major;
            inherit (version) channel;
          };
          tagexclude = ["url"];
          urls = [
            "http://upgrade.mikrotik.com/routeros/NEWESTa${toString version.major}.${version.channel}"
          ];
          data_format = "grok";
          grok_patterns = ["^%{NOTSPACE:version} %{NUMBER:build:int}$"];
        }) cfg.routeros;
      })
      (lib.mkIf (cfg.swos.models != []) {
        inputs.http = lib.map (model: {
          alias = "mikrotik_upgrade_swos_${model}";
          name_override = "mikrotik-upgrade-swos";
          inherit interval;
          tags = {
            inherit model;
          };
          tagexclude = ["url"];
          urls = [
            "http://upgrade.mikrotik.com/swos/${model}.LATEST"
          ];
          data_format = "grok";
          grok_patterns = ["^%{GREEDYDATA:version}\.%{POSINT:build:int}$"];
        }) cfg.swos.models;
      })
    ];
  };
}

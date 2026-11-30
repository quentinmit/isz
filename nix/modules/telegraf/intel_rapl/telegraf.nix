{ lib, config, pkgs, isNixOS, ... }:
let
  cfg = config.isz.telegraf;
in {
  options = with lib; {
    isz.telegraf.intelRapl = mkEnableOption "intel_rapl";
  };
  config = lib.mkMerge [
    (lib.mkIf (isNixOS && cfg.enable && cfg.intelRapl) {
      security.sudo.extraRules = [{
        users = [ "telegraf" ];
        commands = [{
          command = "${pkgs.iszTelegraf.intel_rapl}";
          options = [ "NOSETENV" "NOPASSWD" ];
        }];
      }];
      systemd.services.telegraf.reloadTriggers = [pkgs.iszTelegraf.intel_rapl];
    })
    {
      #_module.check = false;
      services.telegraf.extraConfig = lib.mkIf config.isz.telegraf.intelRapl {
        inputs.execd = [{
          alias = "intel_rapl";
          restart_delay = "10s";
          data_format = "influx";
          command =
            (lib.optional isNixOS "/run/wrappers/bin/sudo")
            ++ [
              pkgs.iszTelegraf.intel_rapl
            ];
          signal = "STDIN";
        }];
      };
    }
  ];
}

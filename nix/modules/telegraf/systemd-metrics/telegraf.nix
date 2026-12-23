{ lib, config, pkgs, ... }:
{
  config = {
    services.telegraf.extraConfig = lib.mkIf (config.isz.telegraf.enable && pkgs.stdenv.hostPlatform.isLinux) {
      inputs.execd = [{
        interval = config.isz.telegraf.interval.cgroup;
        alias = "systemd_user";
        restart_delay = "10s";
        data_format = "influx";
        command = [ (lib.getExe pkgs.iszTelegraf.systemd-metrics) "--get-all" ];
        signal = "STDIN";
      }];
    };
  };
}

{ config, lib, pkgs, ... }:
{
  options.isz.telegraf.nl80211 = {
    enable = lib.mkEnableOption "nl80211 metrics";
  };
  config.services.telegraf.extraConfig = lib.mkIf config.isz.telegraf.nl80211.enable {
    inputs.execd = [{
      interval = config.isz.telegraf.interval.sensors;
      alias = "nl80211";
      restart_delay = "10s";
      data_format = "influx";
      command = [ (lib.getExe pkgs.iszTelegraf.nl80211) ];
      signal = "STDIN";
    }];
  };
}

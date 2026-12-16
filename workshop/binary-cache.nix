{ config, lib, pkgs, ... }:
{
  services.harmonia.cache = {
    enable = true;
    settings.bind = "unix:/run/harmonia/socket";
  };
  services.nginx = {
    upstreams.harmonia.servers."unix:/run/harmonia/socket" = {};
    virtualHosts."nix-cache.isz.wtf" = {
      forceSSL = true;
      enableACME = true;
      locations."/" = {
        proxyPass = "http://harmonia";
        # TODO: Consider exposing externally (with some kind of auth?)
        extraConfig = ''
          allow 172.30.96.0/22;
          allow 192.168.0.0/16;
          deny all;
        '';
      };
    };
  };
}

{ config, lib, pkgs, ... }:
{
  sops.secrets."authentik/apps/arr/client_id" = {};
  sops.secrets."authentik/apps/arr/client_secret" = {};
  services.authentik.apps.arr = {
    name = "Arr";
    type = "proxy";
    host = "arr.isz.wtf";
    groups = [
      "Residents"
    ];
  };
}

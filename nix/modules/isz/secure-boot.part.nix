{ inputs, ... }:
{ config, lib, pkgs, ... }:
{
  imports = [
    inputs.lanzaboote.nixosModules.lanzaboote
  ];
  options = with lib; {
    isz.secureBoot.enable = mkEnableOption "secure boot";
  };
  config = lib.mkIf config.isz.secureBoot.enable {
    boot.loader.efi.canTouchEfiVariables = true;
    boot.loader.systemd-boot = {
      enable = lib.mkForce false;
      memtest86.enable = true;
    };
    boot.lanzaboote = {
      enable = true;
      pkiBundle = "/etc/secureboot";
    };
    boot.initrd.systemd.storePaths = lib.mkIf config.boot.initrd.clevis.enable [
      "${pkgs.tpm2-tools}/bin/tpm2_policypcr"
      "${pkgs.tpm2-tools}/bin/tpm2_startauthsession"
    ];
    environment.systemPackages = with pkgs; [
      efitools
      sbctl
      sbsigntool
      tpm2-tools
    ];
  };
}

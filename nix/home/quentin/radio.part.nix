{ inputs, ... }:
{ config, lib, pkgs, ... }:
{
  options.isz.quentin.radio.enable = lib.mkOption {
    type = lib.types.bool;
    default = config.isz.quentin.enable;
  };

  config = lib.mkIf config.isz.quentin.radio.enable {
    home.packages = with pkgs; [
      inputs.dsd-fme.packages.${pkgs.stdenv.hostPlatform.system}.default
      dsdcc
      #already gpsbabel
      #grig
      hamlib_4
      #already from soapysdr-with-plugins limesuite
      multimon-ng
      rtl-sdr
      rtl_433
      (rx_tools.override {
        soapysdr = soapysdr-with-plugins;
      })
      soapyhackrf
      sdrpp
    ] ++ lib.optionals config.isz.graphical (
      [
        gnuradio
        gpsbabel-gui
        nanovna-saver
        xastir
      ] ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        csdr
        fldigi
        flrig
        #deprecated pothos
        qradiolink
        sdrangel
      ] ++ lib.optionals (!(pkgs.stdenv.hostPlatform.isDarwin && pkgs.stdenv.hostPlatform.isAarch64)) [
        gqrx-portaudio
      ]
    ) ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      gpsd
    ];
  };
}

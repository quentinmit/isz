{ inputs, self, ... }:
{ lib, pkgs, config, options, ... }:
# This config file is loaded by both nixos and nix-darwin, so only options that
# exist on both can be placed here. See ./default.nix and ../darwin/base.nix for
# OS-specific options.
{
  config = {
    time.timeZone = "America/New_York";

    nixpkgs.config.allowUnfree = true;
    nixpkgs.config.problems.handlers."gtk+".broken = "ignore";

    nix.package = lib.mkDefault pkgs.nixVersions.latest;

    assertions = [
      {
        assertion = config.nix.settings.auto-optimise-store -> (lib.versionAtLeast config.nix.package.version "2.33.0");
        message = ''
          auto-optimize-store is broken before Nix 2.33.0 (NixOS/nix#7273)
        '';
      }
    ];

    nix.settings = {
      extra-experimental-features = [ "nix-command" "flakes" ];
      # Preserve source for gcroots to make rebuilding faster.
      keep-outputs = true;
      auto-optimise-store = true;
      trusted-public-keys = [
        "build-arm.isz.wtf-0:GNjLPEmW9L2kiFNDGmNPqqtxSh+v/HYHlyLqkrvf+Vk="
        "goddard.isz.wtf-0:DrWdaSAZghCxQ1eKxrVOu6iRrM2S8fs12baKmL9Hkps="
        "workshop.isz.wtf-0:S2FgFXq36VlNDboJcm1Kf2jcEvGCZW7ZdrA/YtQJLNQ="
      ];
    };

    nix.registry.isz.flake = self;

    home-manager.useGlobalPkgs = true;
    home-manager.useUserPackages = true;
    home-manager.extraSpecialArgs = {
      inherit inputs;
      inherit (inputs)
        affinity-nix
        chemacs2nix
        deploy-rs
        dsd-fme
        wrap;
    };
    home-manager.sharedModules = [
      ({ lib, ... }: {
        # Don't let home-manager set LOCALE_ARCHIVE_2_27, so apps will fall back to LOCALE_ARCHIVE from the OS.
        disabledModules = [ "config/i18n.nix" ];
        # The option needs to exist because it is always set. :(
        options.i18n.glibcLocales = lib.mkOption {
          type = lib.types.package;
          default = config.i18n.glibcLocales;
          readOnly = true;
        };
      })
      self.homeModules.default
    ];

    environment.systemPackages = with pkgs; import ./packages.nix { inherit pkgs; graphical = config.hardware.graphics.enable or true; } ++ [
      # Editors
      (pkgs.vim.customize {
        name = "vim";
        vimrcConfig.packages.default = {
          start = [ pkgs.vimPlugins.vim-nix ];
        };
        vimrcConfig.customRC = "syntax on";
      })
      (if pkgs.stdenv.buildPlatform.config != pkgs.stdenv.hostPlatform.config then
          emacs-nox
        else
          ((emacsPackagesFor emacs-nox).emacsWithPackages (epkgs: [
            epkgs.nix-mode
            epkgs.magit
            epkgs.go-mode
            epkgs.yaml-mode
          ]))
      )
    ];

    programs.wireshark.enable = true;

    environment.etc."snmp/snmp.conf".text = ''
      mibdirs +${pkgs.snmp-mibs}/share/snmp/mibs
      mibdirs +${pkgs.cisco-mibs}/v2
    '';
  };
}

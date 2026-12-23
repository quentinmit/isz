{
  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-compat = {
      url = "github:edolstra/flake-compat";
      flake = false;
    };
    flake-utils.url = "github:numtide/flake-utils";
    nixpkgs.url = "nixpkgs/nixos-26.11";
    nixpkgs-25_05.url = "nixpkgs/nixos-25.05";
    unstable.url = "nixpkgs/nixos-unstable";
    #"github:quentinmit/nixpkgs/xquartz";
    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    nix-index-database.url = "github:Mic92/nix-index-database";
    nix-index-database.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    nixos-hardware.inputs.nixpkgs.follows = "unstable";
    darwin.url = "github:LnL7/nix-darwin/nix-darwin-26.05";
    darwin.inputs.nixpkgs.follows = "nixpkgs";
    deploy-rs.url = "github:serokell/deploy-rs";
    deploy-rs.inputs.nixpkgs.follows = "nixpkgs";
    deploy-rs.inputs.flake-compat.follows = "flake-compat";
    deploy-rs.inputs.utils.follows = "flake-utils";
    rust-overlay.url = "github:oxalica/rust-overlay";
    rust-overlay.inputs.nixpkgs.follows = "nixpkgs";
    cargo2nix.url = "github:cargo2nix/cargo2nix/release-0.11.0";
    cargo2nix.inputs.flake-utils.follows = "flake-utils";
    cargo2nix.inputs.flake-compat.follows = "flake-compat";
    cargo2nix.inputs.nixpkgs.follows = "nixpkgs";
    cargo2nix.inputs.rust-overlay.follows = "rust-overlay";
    plasma-manager.url = "github:pjones/plasma-manager";
    plasma-manager.inputs.nixpkgs.follows = "nixpkgs";
    plasma-manager.inputs.home-manager.follows = "home-manager";
    py-profinet.url = "github:quentinmit/py-profinet/asyncio";
    py-profinet.inputs.flake-utils.follows = "flake-utils";
    Jovian-NixOS.url = "github:Jovian-Experiments/Jovian-NixOS";
    Jovian-NixOS.inputs.nixpkgs.follows = "nixpkgs";
    nixgl.url = "github:guibou/nixGL";
    nixgl.inputs.nixpkgs.follows = "nixpkgs";
    nixgl.inputs.flake-utils.follows = "flake-utils";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    authentik.url = "github:nix-community/authentik-nix";
    authentik.inputs.flake-utils.follows = "flake-utils";
    authentik.inputs.flake-compat.follows = "flake-compat";
    authentik.inputs.flake-parts.follows = "flake-parts";
    bluechips.url = "github:quentinmit/bluechips";
    bluechips.inputs.nixpkgs.follows = "nixpkgs";
    bluechips.inputs.flake-utils.follows = "flake-utils";
    lanzaboote.url = "github:nix-community/lanzaboote/v1.1.0";
    lanzaboote.inputs.nixpkgs.follows = "nixpkgs";
    lanzaboote.inputs.rust-overlay.follows = "rust-overlay";
    mosh-server-upnp.url = "github:quentinmit/mosh-server-upnp/nix-flake-update";#"github:arcnmx/mosh-server-upnp";
    mosh-server-upnp.inputs.nixpkgs.follows = "nixpkgs";
    gradle2nix.url = "github:tadfisher/gradle2nix/v2";
    gradle2nix.inputs.nixpkgs.follows = "nixpkgs";
    gradle2nix.inputs.flake-utils.follows = "flake-utils";
    oom-hardware.url = "github:robertjakub/oom-hardware/main";
    nixos-inventree.url = "github:Gigahawk/nixos-inventree";
    nixos-inventree.inputs.nixpkgs.follows = "unstable";
    nixos-inventree.inputs.flake-parts.follows = "flake-parts";
    chemacs2nix.url = "github:league/chemacs2nix";
    chemacs2nix.inputs.home-manager.follows = "home-manager";
    chemacs2nix.inputs.pre-commit-hooks.follows = "";
    nixos-meshtastic.url = "github:quentinmit/nixos-meshtastic/source-build";
    nixos-meshtastic.inputs.nixpkgs.follows = "nixpkgs";
    nixos-avf.url = "github:quentinmit/nixos-avf";
    nixos-avf.inputs.nixpkgs.follows = "nixpkgs";
    affinity-nix.url = "github:mrshmllow/affinity-nix";
    affinity-nix.inputs.flake-parts.follows = "flake-parts";
    dsd-fme.url = "github:lwvmobile/dsd-fme";
    dsd-fme.inputs.flake-parts.follows = "flake-parts";
    wrap.url = "github:rti/nixwrap";
    wrap.inputs.nixpkgs.follows = "nixpkgs";
    wrap.inputs.flake-utils.follows = "flake-utils";
    easy-hosts.url = "github:tgirlcloud/easy-hosts";
    uv2nix.url = "github:pyproject-nix/uv2nix";
    uv2nix.inputs.nixpkgs.follows = "nixpkgs";
    authentik.inputs.uv2nix.follows = "uv2nix";
    nixos-inventree.inputs.uv2nix.follows = "uv2nix";
  };
  outputs = inputs@{ flake-parts, ... }:
    # https://flake.parts/module-arguments.html
    flake-parts.lib.mkFlake { inherit inputs; } (top@{ config, withSystem, moduleWithSystem, lib, self, ... }: let
      importArgs = {
        inherit
          self
          inputs
          top
          moduleWithSystem
          importFlakeModule
        ;
      };
      importFlakeModule = path: lib.modules.importApply path importArgs;
    in {
      debug = true;
      imports = [
        inputs.easy-hosts.flakeModule
        inputs.home-manager.flakeModules.home-manager
        (importFlakeModule ./parts/hosts.nix)
        (importFlakeModule ./parts/modules.nix)
      ];
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      flake = {
        overlays.multiVersion = final: prev: {
          pkgsNativeGnu64 = import inputs.nixpkgs { system = "x86_64-linux"; };
          unstable = import inputs.unstable {
            inherit (final.stdenv.hostPlatform) system;
            inherit (final) config;
            overlays = [
              self.overlays.newPackages
              #self.overlays.stable
              self.overlays.unstable
              inputs.py-profinet.overlays.default
              inputs.Jovian-NixOS.overlays.default
              inputs.bluechips.overlays.default
            ];
          };
          inherit (inputs.gradle2nix.packages.${final.stdenv.hostPlatform.system or "x86_64-linux"}) gradle2nix;
        };
        overlays.newPackages = import ./nix/pkgs/all-packages.nix;
        overlays.stable = import ./nix/pkgs/overlays.nix;
        overlays.stable-darwin = import ./nix/pkgs/darwin-overlays.nix;
        overlays.mosh-server-upnp = final: prev: {
          mosh-server-upnp = final.callPackage inputs.mosh-server-upnp.flakes.args.packages.mosh-server-upnp {};
        };
        overlays.default = lib.composeManyExtensions [
          self.overlays.multiVersion
          self.overlays.newPackages
          self.overlays.stable
          self.overlays.stable-darwin
          self.overlays.mosh-server-upnp
          inputs.cargo2nix.overlays.default
          inputs.deploy-rs.overlays.default
        ];
        overlays.unstable = import ./nix/pkgs/unstable-overlays.nix;

        homeConfigurations.deck = inputs.home-manager.lib.homeManagerConfiguration {
          pkgs = import inputs.nixpkgs {
            system = "x86_64-linux";
          };
          modules = [
            self.homeModules.default
            {
              nixpkgs.overlays = [
                self.overlays.default
              ];
            }
            ./steamdeck/deck.nix
          ];
          extraSpecialArgs = {
            inherit self inputs;
          };
        };
        deploy.nodes = (lib.genAttrs [
          "atlas"
          "atlas.comclub.org"
          "bedroom-pi"
          "build-arm"
          "droid"
          "heartofgold"
          "mnemosyne"
          "rascsi"
          "uconsole"
          "workshop"
        ] (name: let
          cfg = self.nixosConfigurations.${name};
          in {
            sshUser = "root";
            hostname = cfg.config.networking.fqdn;
            profiles.system.path = inputs.deploy-rs.lib.${cfg.pkgs.stdenv.hostPlatform.system}.activate.nixos cfg;
          })) // {
            steamdeck = {
              hostname = "steamdeck.isz.wtf";
              # sshOpts doesn't work because of https://github.com/NixOS/nix/issues/8292
              #sshOpts = [ "source" "/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh;" ];
              #profiles.sys = {
              #  sshUser = "root";
              #  path = deploy-rs.lib.x86_64-linux.activate.custom self.steamdeckSys "./bin/nix-sys";
              #};
              profiles.deck = {
                sshUser = "deck";
                path = inputs.deploy-rs.lib.${self.homeConfigurations.deck.pkgs.stdenv.hostPlatform.system}.activate.home-manager self.homeConfigurations.deck;
              };
            };
          };
        steamdeckSys = import ./steamdeck/sys.nix { inherit self; inherit (inputs) nixpkgs; };
        steamdeckSysext = import ./nix/sysext.nix {
          inherit self;
          inherit (inputs) nixpkgs;
          system = "x86_64-linux";
          modules = [
            ./steamdeck/configuration.nix
          ];
        };
        checks = builtins.mapAttrs (system: deployLib: deployLib.deployChecks self.deploy) inputs.deploy-rs.lib;
        hydraJobs = {
          checks = withSystem "x86_64-linux" (ctx@{ self', pkgs, ...}: self'.checks);
          nixos = lib.mapAttrs (
            _: cfg: cfg.config.system.build.toplevel
          ) self.nixosConfigurations;
          # pkgs.releaseTools.aggregate {
          #   name = "checks";
          #   constituents = builtins.attrValues self'.checks;
          # });
        };
      };
      perSystem = { system, config, pkgs, ... }: {
        _module.args.pkgs = import inputs.nixpkgs {
          inherit system;
          overlays = [
            self.overlays.default
          ];
          config.allowUnfree = true;
        };
        legacyPackages = pkgs;
        devShells.nl80211 = pkgs.iszTelegraf.nl80211.devShell;
        devShells.systemd-metrics = import ./nix/modules/telegraf/systemd-metrics/shell.nix { inherit pkgs; };
        devShells.esphome = pkgs.callPackage ./workshop/esphome/shell.nix { inherit (pkgs.unstable) esphome; };
        devShells.pico-sdk = pkgs.mkShell {
          buildInputs = with pkgs; [
            gcc-arm-embedded
            picotool
            pico-sdk-full
            cmake python3  # build requirements for pico-sdk
            udisks         # Interact with bootloader filesystem
            tio            # terminal program to interface with serial
          ];
          shellHook = ''
            export PICO_SDK_PATH=${pkgs.pico-sdk-full}/lib/pico-sdk
          '';
        };
      };
    });
}

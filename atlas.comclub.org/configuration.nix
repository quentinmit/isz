{ config, pkgs, lib, modulesPath, inputs, ... }:
{
  imports = [
    ./disko.nix
    ./networking.nix
    ./libvirt.nix
    ./users.nix
    ./dovecot.nix
    ./nginx.nix
    ./home-assistant.nix
    ./apcupsd.nix
    ./postfix.nix
    ./ddclient.nix
    ./timecapsule.nix
    "${inputs.nixos-hardware}/common/cpu/intel/coffee-lake"
  ];

  nixpkgs.hostPlatform = { system = "x86_64-linux"; };

  sops.defaultSopsFile = ./secrets.yaml;

  virtualisation = let
    vmVariant = {
      users.users.root.hashedPassword = "";
      boot.initrd.systemd.emergencyAccess = true;
      services.locate.enable = lib.mkForce false;
      services.ddclient.enable = lib.mkForce false;
      systemd.network.networks.br0 = {
        networkConfig.DHCP = lib.mkForce "ipv4";
        networkConfig.Address = lib.mkForce [];
        networkConfig.Gateway = lib.mkForce [];
        networkConfig.DNS = lib.mkForce [];
      };
    };
  in {
    inherit vmVariant;
    vmVariantWithDisko = vmVariant // {
      disko.devices.zpool.zpool = {
        rootFsOptions.keylocation = "file:///tmp/secret.key";
        preCreateHook = "echo 'secretsecret' > /tmp/secret.key";
        postCreateHook = "zfs set keylocation=prompt zpool";
      };
    };
  };

  isz.secureBoot.enable = true;
  boot.lanzaboote.pkiBundle = lib.mkForce "/var/lib/sbctl";
  boot.lanzaboote.extraEfiSysMountPoints =  [ "/boot2" ];
  boot.zfs.requestEncryptionCredentials = ["zpool"];
  boot.zfs.forceImportRoot = false;

  boot = {
    initrd.availableKernelModules = [
      "xhci_pci"
      "ahci"
      "nvme"
      "usbhid"
      "usb_storage"
      "sd_mod"
      "sr_mod"
    ];
    kernelModules = [ "kvm-intel" ];

    consoleLogLevel = 9;
    kernelParams = [
      "rootwait"

      "consoleblank=0" # disable console blanking(screen saver)

      ''dyndbg="file drivers/base/firmware_loader/main.c +fmp"''
    ];

    extraModulePackages = [((pkgs.callPackage ../nix/kernel-module.nix {
      inherit (config.boot.kernelPackages) kernel;
      modulePath = "drivers/edac";
    }).overrideAttrs {
      patches = [
        ./linux-edac.patch
      ];
    })];
  };

  boot.initrd.clevis = {
    enable = true;
    # Don't use in VM builds
    devices.zpool = lib.mkIf config.boot.zfs.enabled {
      secretFile = "${./zpool.jwe}";
    };
  };

  isz.syncoid = {
    enable = true;
    targets.mnemosyne.pool = "tank";
  };

  networking.hostName = "atlas";
  networking.domain = "comclub.org";
  networking.hostId = "b28d99fc";

  isz.openssh = {
    hostKeyTypes = ["ecdsa" "ed25519"];
    #useSops = true;
  };

  services.openssh = {
    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;
    extraConfig = ''
      Match Address 192.168.0.0/24
        PasswordAuthentication yes
        KbdInteractiveAuthentication yes
    '';
  };

  hardware.rasdaemon.enable = true;

  isz.telegraf = {
    enable = true;
    intelRapl = true;
    drm = true;
  };

  isz.vector = {
    enable = true;
  };

  boot.swraid.mdadmConf = ''
    MAILADDR root@comclub.org
  '';

  system.stateVersion = "25.05";

  users.users.root = {};

  environment.systemPackages = with pkgs; [
    alpine
  ];
}

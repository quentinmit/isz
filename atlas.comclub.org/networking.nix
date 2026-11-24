{ config, pkgs, ... }:
{
  networking.useDHCP = false;
  networking.useNetworkd = true;
  systemd.network.netdevs.br0 = {
    netdevConfig.Name = "br0";
    netdevConfig.Kind = "bridge";
  };
  # /etc/sysctl.d/50-default.conf sets rp_filter to 2
  # If systemd-sysctl is (re)started after systemd-networkd, it will re-enable rp_filter.
  boot.kernel.sysctl = {
    "net.ipv4.conf.default.rp_filter" = 0;
    "net.ipv4.conf.*.rp_filter" = 0;
    "net.ipv4.conf.br0.rp_filter" = 0;
    "net.ipv4.conf.lo.rp_filter" = 0;
  };
  systemd.network.networks = {
    br0 = {
      name = "br0";
      networkConfig.IPv4ReversePathFilter = "no";
      networkConfig = {
        Address = [
          "192.168.0.254/24"
          "192.0.2.254/24" # Alternate address for mail.comclub.org for Gmail Android IMAP.
        ];
        Gateway = "192.168.0.1";
        DNS = ["192.168.0.1"];
        Domains = ["comclub.org"];
      };
      routingPolicyRules = [{
        Family = "ipv4";
        FirewallMark = 5;
        Table = 500;
      }];
      routes = [{
        Destination = "192.168.0.5";
        Table = 500;
      }];
    };
    lo = {
      name = "lo";
      networkConfig.IPv4ReversePathFilter = "no";
      routes = [{
        Destination = "0.0.0.0/0";
        Type = "local";
        Table = 500;
      }];
    };
    bridge-physical = {
      matchConfig.Name = [
        "eno1" # Upper port
        "eth0" # VM
        "enp2s0" # Lower port
        "eth1" # VM
      ];
      networkConfig = {
        Bridge = "br0";
        LinkLocalAddressing = "no";
        LLDP = true;
        EmitLLDP = true;
      };
    };
  };
  networking = {
    nftables.enable = true;
    firewall.enable = false;
    nftables.preCheckRuleset = ''
      sed 's/skuid nginx/skuid nobody/g' -i ruleset.conf
      sed 's/meta broute set 1//g' -i ruleset.conf
    '';
    nftables.tables.filter = {
      family = "ip";
      content = ''
        chain output {
          type filter hook output priority filter;
          ip daddr 192.168.0.5 tcp dport 80 skuid ${config.services.nginx.user} counter ct mark set 5
        }
        chain setmark {
          type filter hook prerouting priority mangle; policy accept;
          ct mark 5 meta mark set ct mark counter accept
        }
      '';
    };
    nftables.tables.br = {
      family = "bridge";
      content = ''
        chain prerouting {
          type filter hook prerouting priority -250; policy accept;
          iifname "vnet*" ip saddr 192.168.0.5 tcp sport 80 counter meta broute set 1 accept
        }
      '';
    };
  };
  systemd.network.config.networkConfig.IPv4Forwarding = true;
}

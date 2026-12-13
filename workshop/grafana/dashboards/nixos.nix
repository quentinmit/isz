{ config, lib, ... }:
{
  config.isz.grafana.dashboardsV2."nixos" = {
    title = "NixOS";
    layout = lib.mkOptionDefault {
      # Use mkOptionDefault so we still get the automatic population of spec.items
      spec.fillScreen = true;
      spec.maxColumnCount = 1;
    };
    panels.last-updated = {
      influx.query = ''
        import "join"
        import "strings"

        registry = from(bucket: "icestationzebra")
          |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
          |> filter(fn: (r) => r["_measurement"] == "nix_registry")
          |> filter(fn: (r) => r["_field"] == "lastModified")
          |> last()
          |> map(fn: (r) => ({r with _value: r._value * 1000., _field: strings.split(v: r.registry_path, t: "/")[2]}))
          |> keep(columns: ["_time", "host", "_field", "_value"])
          |> pivot(rowKey: ["_time"], columnKey: ["_field"], valueColumn: "_value")
          |> group()

        kernel = from(bucket: "icestationzebra")
          |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
          |> filter(fn: (r) => r["_measurement"] == "nix_boot_json")
          |> filter(fn: (r) => r["_field"] == "kernel_derivation_name")
          |> last()
          |> map(fn: (r) => ({r with _field: strings.split(v: r.boot_json_path, t: "/")[2] + "-kernel"}))
          |> keep(columns: ["_time", "host", "_field", "_value"])
          |> pivot(rowKey: ["_time"], columnKey: ["_field"], valueColumn: "_value")
          |> group()

        join.left(
          left: registry,
          right: kernel,
          on: (l, r) => l.host == r.host,
          as: (l, r) => ({l with "booted-kernel": r["booted-system-kernel"], "next-kernel": r["current-system-kernel"]})
        )
          |> yield(name: "last")
      '';
      spec.title = "isz lastUpdated";
      spec.vizConfig = {
        group = "table";
        #spec.options.showHeader = true;
        spec.fieldConfig.defaults = {
          unit = "dateTimeAsSystem";
        };
      };
    };
    panels.mikrotik-updates = {
      spec.title = "Mikrotik updates";
      greptime = [
        {
          database = "mikrotik";
          table = ":system:routerboard";
          tags = [
            "hostname"
          ];
          fields = [
            {
              expression = "'firmware'";
              name = "type";
            }
            {
              expression = ''"current-firmware"'';
              name = "installed-version";
            }
            {
              expression = ''"upgrade-firmware"'';
              name = "latest-version";
            }
          ];
          fn = "last1";
        }
        {
          database = "mikrotik";
          table = ":system:package:update";
          tags = [
            "hostname"
          ];
          fields = [
            {
              expression = "'routeros'";
              name = "type";
            }
            "installed-version"
            "latest-version"
            "status"
          ];
          fn = "last1";
        }
        {
          database = "mikrotik";
          table = "swos";
          tags = [
            "hostname"
          ];
          fields = [
            {
              expression = "'swos'";
              name = "type";
            }
            "installed-version"
          ];
          fn = "last1";
        }
      ];
      spec.data.spec.transformations = [
        { group = "merge"; }
        {
          group = "sortBy";
          spec.options.sort = [
            { field = "hostname"; }
          ];
        }
      ];
      spec.vizConfig = {
        group = "table";
      };
    };
  };
}

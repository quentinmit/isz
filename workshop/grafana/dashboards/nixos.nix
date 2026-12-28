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
          rawSql = ''
            WITH latest AS (
              SELECT DISTINCT ON (major, channel)
                major, channel, version
              FROM mikrotik."upgrade-routeros"
              WHERE
                ($__timeFilter(greptime_timestamp))
              ORDER BY major, channel, greptime_timestamp DESC
            )
            SELECT DISTINCT ON (hostname)
              greptime_timestamp,
              hostname, 'routeros' AS "type", "installed-version", COALESCE("latest-version", latest.version) AS "latest-version", status
            FROM
              "mikrotik".":system:package:update" u
            LEFT JOIN latest ON latest.major = CAST(substr_index("installed-version", '.', 1) AS int) AND latest.channel = u.channel
            WHERE
              ($__timeFilter(greptime_timestamp))
            ORDER BY hostname, greptime_timestamp DESC
          '';
        }
        {
          rawSql = ''
            WITH latest AS (
              SELECT DISTINCT ON (model)
                model, version
              FROM mikrotik."upgrade-swos"
              WHERE
                ($__timeFilter(greptime_timestamp))
              ORDER BY model, greptime_timestamp DESC
            )
            SELECT DISTINCT ON (hostname)
              greptime_timestamp,
              hostname, ('swos') AS "type", "installed-version", latest.version AS "latest-version"
            FROM
              "mikrotik"."swos" s
            LEFT JOIN latest ON latest.model = lower(substr_index(s."board-name", '-', 1))
            WHERE
              ($__timeFilter(greptime_timestamp))
            ORDER BY hostname, greptime_timestamp DESC
          '';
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

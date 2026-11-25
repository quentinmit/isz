{ config, pkgs, lib, ... }:

{
  config.isz.grafana.dashboardsV2."Experimental/e7207092-4f83-42bc-b84c-c934b22aa909" = { config, ... }: {
    options = {
      panels = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          options.influx = lib.mkOption {
            type = let
              module = lib.types.submodule ({ ... }: {
                filter.host = lib.mkDefault {
                  op = "=~";
                  values = ["^\${host:regex}$"];
                };
              });
            in lib.types.either module (lib.types.listOf module);
          };
          config.spec.data.spec.queryOptions.interval = lib.mkDefault "60s";
        });
      };
    };
    config = {
      title = "systemd";
      layout = lib.mkOptionDefault {
        spec.maxColumnCount = 1;
        spec.rowHeightMode = "custom";
        spec.rowHeight = 1024;
      };
      variables = {
        host = {
          influx.predicate = ''r["_measurement"] == "systemd_unit"'';
          spec.label = "Host";
          spec.multi = true;
        };
      };
      panels.cpu-usage-table = {
        spec.title = "CPU Usage";
        spec.vizConfig.group = "table";
        spec.vizConfig.spec.fieldConfig.defaults = {
          custom.filterable = true;
        };
        influx.filter._measurement = "systemd_unit";
        influx.filter._field = "CPUUsageNSec";
        influx.fn = "derivative";
        influx.extra = ''
          |> map(fn: (r) => ({r with _value: r._value / 1000000000.}))
        '';
        spec.vizConfig.spec.fieldConfig.defaults = {
          unit = "percentunit";
        };
        spec.data.spec.transformations = [
          { group = "timeSeriesTable"; }
        ];
      };
      panels.cpu-usage-graph = {
        spec.title = "Unit CPU usage";
        influx.query = ''
          import "join"

          systemd = from(bucket: v.defaultBucket)
            |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
            |> filter(fn: (r) => r["_measurement"] == "systemd_unit")
            |> filter(fn: (r) => r["_field"] == "CPUUsageNSec")
            |> aggregateWindow(every: v.windowPeriod, fn: last, createEmpty: false)
            |> derivative(unit: 1s, nonNegative: true)
            |> pivot(rowKey:["_time"], columnKey: ["_field"], valueColumn: "_value")
            |> map(fn: (r) => ({r with
              path: if exists r.ControlGroup and r.ControlGroup != "" then ("/sys/fs/cgroup" + (if r.ControlGroup == "/" then "" else r.ControlGroup)) else ("/unit/" + r.Id),
              Slice: if exists r.Slice then r.Slice else ""
            }))
            |> drop(columns: ["_measurement", "_start", "_stop", "ControlGroup"])
            |> group(columns: ["host", "path"])

          cgroup = from(bucket: v.defaultBucket)
            |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
            |> filter(fn: (r) => r["_measurement"] == "cgroup")
            |> filter(fn: (r) => r["_field"] == "cpu.stat.user_usec" or r["_field"] == "cpu.stat.system_usec")
            |> aggregateWindow(every: v.windowPeriod, fn: last, createEmpty: false)
            |> derivative(unit: 1s, nonNegative: true)
            |> pivot(rowKey:["_time"], columnKey: ["_field"], valueColumn: "_value")
            |> drop(columns: ["_measurement", "_start", "_stop"])
            |> group(columns: ["host", "path"])

          join.full(
            left: systemd,
            right: cgroup,
            on: (l, r) => (l.host == r.host and l.path == r.path and l._time == r._time),
            as: (l, r) => {
              time = if exists l._time then l._time else r._time
              host = if exists l.host then l.host else r.host
              path = if exists l.path then l.path else r.path
              return {_time: time, host: host, path: path, Id: l.Id, unit_type: l.unit_type,
              Slice: l.Slice,
              CPUUsageNSec: l.CPUUsageNSec,
              "cpu.stat.user_usec": r["cpu.stat.user_usec"],
              "cpu.stat.system_usec": r["cpu.stat.system_usec"]
              }
            })
            |> group(columns: ["_start", "_stop", "host", "path", "Id", "Slice", "unit_type"])
        '';
      };
      panels.trend-test = {
        spec.title = "trend test";
        spec.vizConfig.group = "table";
        spec.vizConfig.spec.fieldConfig.defaults = {
          custom.filterable = true;
        };
        influx.query = ''
          from (bucket: v.defaultBucket)
          |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
          //|> filter(fn: (r) => r["_field"] == "IOReadBytes" or r["_field"] == "IOWriteBytes")
          |> filter(fn: (r) => r["_measurement"] == "systemd_unit")
          |> filter(fn: (r) => r._field != "ActiveState")
          //|> filter(fn: (r) => r["host"] =~ /^''${host:regex}$/)
          |> aggregateWindow(every: v.windowPeriod, fn: last)
          |> derivative(unit: 1s, nonNegative: true)
          |> map(fn: (r) => ({r with field: r._field}))
          |> group(columns: ["_start", "_stop", "host", "Id", "Slice", "unit_type", "ControlGroup", "field", "_measurement", "_field"])
        '';
        fields.CPUUsageNSec.unit = "percentunit";
        fields."/.*Bytes/".unit = "Bps";
        fields.MemoryCurrent.unit = "bytes";
        fields."ControlGroup\\field".custom.width = 352;
        spec.data.spec.transformations = [
          { group = "timeSeriesTable"; }
          {
            group = "groupingToMatrix";
            spec.options = {
              columnField = "field";
              emptyValue = "null";
              rowField = "ControlGroup";
              valueField = "Trend";
            };
          }
        ];
      };
      panels.units-table = let
        fields = [
          { name = "host"; }
          { name = "Slice"; properties.custom.hidden = true; }
          { name = "Id"; properties.custom.hidden = true; }
          {
            name = "ControlGroup"; value = ''
              if (exists r.ControlGroup and r.ControlGroup != "") then r.ControlGroup else ((if (exists r.Slice and r.Slice != "" and r.Slice != "-.slice") then "/" + r.Slice else "") + "/" + r.Id + " (missing)")
            '';
            properties = {
              custom.width = 400;
            };
          }
          {
            name = "State"; value = ''
              r.ActiveState + (if exists r.SubState then "/" + r.SubState else "")
            '';
            properties.custom.width = 115;
          }
          {
            name = "Uptime";
            unit = "dateTimeFromNow";
            value = ''
              if r.ActiveState == "active" then r.ActiveEnterTimestamp/1000 else debug.null(type: "int")
            '';
            properties.custom.width = 110;
          }
          {
            name = "NRestarts";
            properties = {
              custom.width = 100;
              custom.cellOptions.type = "color-background";
              color.mode = "thresholds";
              thresholds.mode = "absolute";
              thresholds.steps = [
                { value = null; color = "transparent"; }
                { value = 0; color = "green"; }
                { value = 1; color = "red"; }
              ];
            };
          }
          {
            name = "CPU";
            unit = "percentunit";
            value = ''
              r.CPUUsageNSec / 1000000000.
            '';
            properties.custom.width = 90;
            properties.decimals = 1;
          }
          {
            name = "Memory";
            unit = "bytes";
            value = ''
              r.MemoryCurrent
            '';
            properties.custom.width = 90;
          }
          { name = "IPIngressBytes"; unit = "Bps"; }
          { name = "IPEgressBytes"; unit = "Bps"; }
          { name = "IPIngressPackets"; unit = "pps"; }
          { name = "IPEgressPackets"; unit = "pps"; }
          { name = "IOReadBytes"; unit = "Bps"; }
          { name = "IOWriteBytes"; unit = "Bps"; }
          { name = "IOReadOperations"; unit = "iops"; }
          { name = "IOWriteOperations"; unit = "iops"; }
        ];
        queryRecord = lib.concatMapStringsSep ",\n" (field: let
          name = lib.strings.escapeNixIdentifier field.name;
          value = field.value or "r[${lib.strings.escapeNixString field.name}]";
          in ''  ${name}: ${value}''
        ) fields;
      in {
        spec.title = "systemd units";
        spec.vizConfig.group = "table";
        spec.vizConfig.spec.fieldConfig.defaults = {
          custom.filterable = true;
        };
        influx.query = ''
          import "internal/debug"
          from (bucket: v.defaultBucket)
            |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
            |> filter(fn: (r) => r["_measurement"] == "systemd_unit")
            |> filter(fn: (r) => (not exists r.LoadState or r.LoadState != "not-found"))
            //|> filter(fn: (r) => r["host"] =~ /^''${host:regex}$/)
            |> aggregateWindow(every: v.windowPeriod, fn: last, createEmpty: false)
            |> filter(fn: (r) => r._field !~ /.*Timestamp$/ or int(v: r._value) > 0)
            |> pivot(rowKey:["_time"], columnKey: ["_field"], valueColumn: "_value")
            |> group(columns: ["_measurement", "_field", "host", "Id"])
            |> sort(columns: ["_time"])
            //|> aggregateWindow(every: v.windowPeriod, fn: last)
            |> derivative(unit: 1s, nonNegative: true, columns: ["IPIngressBytes", "IPEgressBytes", "IPIngressPackets", "IPEgressPackets", "CPUUsageNSec", "IOReadBytes", "IOWriteBytes", "IOReadOperations", "IOWriteOperations"])
            |> last(column: "_stop")
            |> drop(columns: ["_start", "_stop", "_measurement", "unit_type"])
            |> map(fn: (r) => ({
              ${queryRecord}
            }))
            |> group()
        '';
        fields = builtins.listToAttrs (builtins.map (field: lib.nameValuePair field.name ({
          unit = lib.mkIf (field ? unit) field.unit;
        } // (field.properties or {}))) fields);
        fieldOrder = builtins.map (field: field.name) fields;
        spec.data.spec.transformations = lib.mkBefore [
          {
            group = "sortBy";
            spec.options.sort = [
              { field = "host"; }
              { field = "ControlGroup"; }
            ];
          }
        ];
      };
      panels.memory-usage-sankey = {
        spec.vizConfig.group = "volkovlabs-echarts-panel";
        spec.title = "Unit Memory Usage";
        influx.filter._measurement = "systemd_unit";
        influx.filter._field = "MemoryCurrent";
        influx.fn = "last1";
        influx.imports = ["regexp"];
        influx.extra = ''
          |> map(fn: (r) => ({r with ControlGroup: if (exists r.ControlGroup and r.ControlGroup != "") then r.ControlGroup else ((if (exists r.Slice and r.Slice != "" and r.Slice != "-.slice") then "/" + r.Slice else "") + "/" + r.Id)}))
          |> map(fn: (r) => ({r with Parent: if exists r.Slice then regexp.replaceAllString(r: /^(((.+)\/)|(\/))[^\/]+$/, v: r.ControlGroup, t: "$3$4") else ""}))
          |> group(columns: ["_start", "_stop", "_measurement", "_field", "ControlGroup", "Slice", "host", "Id", "LoadState", "unit_type", "Parent"])
        '';
        spec.vizConfig.spec.options = {
          renderer = "canvas";
          getOption = ''
            const { getValueFormat, formattedValueToString } = System.get(System.resolve("@grafana/data"));

            const memoryCurrent = context.panel.data.series.map((s) => s.fields.find(f => f.name == "MemoryCurrent"));

            const seriesData = memoryCurrent.map(
              (f) => ({
                id: f.labels.ControlGroup,
                labelText: f.labels.Id,
                value: (f.values.buffer || f.values)[0],
                depth: (f.labels.ControlGroup == "/") ? 0 : (Array.from(f.labels.ControlGroup).filter(c => c == "/").length),
              })
            );

            const links = memoryCurrent.map(
              (f) => {
                return {
                  source: f.labels.Parent || "",
                  target: f.labels.ControlGroup,
                  value: (f.values.buffer || f.values)[0],
                }
              }
            );

            const bytesFormat = getValueFormat("bytes");

            const series = {
              type: 'sankey',
              layout: 'none',
              emphasis: {
                focus: 'trajectory'
              },
              label: { formatter: params => params.data.labelText },
              edgeLabel: {
                show: true,
                formatter: params => formattedValueToString(bytesFormat(params.value, undefined, undefined, undefined))
              },
              roam: true,
              data: seriesData,
              links: links
            }

            return {
              backgroundColor: 'transparent',
              series,
            };
          '';
        };
      };
    };
  };
}

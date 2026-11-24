{ config, pkgs, lib, ... }:
let
  inherit (import ../../../nix/modules/isz-grafana/lib.nix { inherit config pkgs lib; })
    fluxValue
  ;
in {
  config.isz.grafana.dashboardsV2."Experimental/b1b8a9c9-47ce-4951-9f7c-4571bb38afd7" = _: {
    options.panels = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule ({ config, ... }: {
        options.amdgpu.name = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
        };
        options.amdgpu.unit = lib.mkOption {
          type = lib.types.str;
        };
        config = let
          inherit (config.amdgpu) name unit;
          scalingFactor = if unit == "MHz" then 1000000.0 else 1.0;
          unitName = if unit == "MHz" then "hertz" else unit;
        in lib.mkIf (name != null) {
          spec.title = name;
          spec.data.spec.queryOptions.interval = "10s";
          influx.query = ''
            import "join"

            cumulative = from(bucket: v.defaultBucket)
              |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
              |> filter(fn: (r) => r["_measurement"] == "amdgpu")
              |> filter(fn: (r) => r["_field"] == "${name}")
              |> filter(fn: (r) => r["host"] =~ /^''${host:regex}$/)
              |> aggregateWindow(every: v.windowPeriod, fn: last, createEmpty: false)
              |> difference(nonNegative: true, columns: ["_value"])
              |> group(columns: ["_value", "le"], mode: "except")
              |> map(fn: (r) => ({r with le: float(v: r.le) * ${fluxValue scalingFactor}}))

            zeros = cumulative |> first()
              |> map(fn: (r) => ({r with _value: 0, le: 0.0}))

            buckets = union(tables: [zeros, cumulative])
              |> sort(columns: ["le"])
              |> difference(nonNegative: true)
              |> keep(columns: ["_time", "_value", "le"])
              |> group(columns: ["_time", "le"])
              |> sum()
              |> group()

            counts = from(bucket: v.defaultBucket)
              |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
              |> filter(fn: (r) => r["_measurement"] == "amdgpu")
              |> filter(fn: (r) => r["_field"] == "${name}_count")
              |> filter(fn: (r) => r["host"] =~ /^''${host:regex}$/)
              |> aggregateWindow(every: v.windowPeriod, fn: last, createEmpty: false)
              |> difference(nonNegative: true, columns: ["_value"])
              |> group(columns: ["_time"])
              |> sum()
              |> group()
              |> keep(columns: ["_time", "_value"])

            joined = join.inner(
              left: buckets,
              right: counts,
              on: (l, r) => l._time == r._time,
              as: (l, r) => ({l with counts: r._value}),
            )
              |> group(columns: ["le"])
              |> map(fn: (r) => ({_time: r._time, _value: float(v: r._value)/float(v: r.counts), le: r.le}))
            joined
          '';
          spec.vizConfig.group = "heatmap";
          spec.vizConfig.spec.options = {
            calculate = false;
            cellGap = 0;
            color.scheme = "Turbo";
            yAxis.unit = unitName;
            cellValues.unit = "percentunit";
            tooltip.yHistogram = true;
            filterValues.le = -1; # Don't filter cells
          };
        };
      }));
    };
    config = {
      title = "amdgpu";
      variables = {
        host = {
          influx.predicate = ''r["_measurement"] == "amdgpu"'';
          spec.label = "Host";
          spec.includeAll = false;
        };
      };
      layout = lib.mkOptionDefault { spec.maxColumnCount = 2; };
      panels.average_core_power = {
        amdgpu.name = "average_core_power";
        amdgpu.unit = "mwatt";
      };
      panels.average_cpu_power = {
        amdgpu.name = "average_cpu_power";
        amdgpu.unit = "mwatt";
      };
      panels.average_gfx_power = {
        amdgpu.name = "average_gfx_power";
        amdgpu.unit = "mwatt";
      };
      panels.current_coreclk = {
        amdgpu.name = "current_coreclk";
        amdgpu.unit = "MHz";
      };
      panels.average_gfx_activity = {
        amdgpu.name = "average_gfx_activity";
        amdgpu.unit = "percent"; # Header says unit is centi, but values seem much too large.
      };
    };
  };
}

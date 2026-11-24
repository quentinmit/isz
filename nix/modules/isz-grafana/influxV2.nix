{ config, pkgs, lib
, extraInfluxFilter ? {}
, ... }:
let
  inherit (import ./lib.nix { inherit config pkgs lib; })
    dashboardFormat
    fluxFilter
    fluxValue
    toProperties
  ;
in {
  config.spec = let
    g = config;
  in lib.mkMerge [
    (lib.mkIf (g.influx != []) (let
      queries = lib.imap0 (i: influx:
        let
          refId = "Influx${lib.elemAt [ "A" "B" "C" "D" "E" "F" "G" "H" "I" "J" "K" "L" "M" "N" "O" "P" "Q" "R" "S" "T" "U" "V" "W" "X" "Y" "Z" ] i}";
        in {
          panelQuery.spec = influx.panelQuery.spec // {
            inherit refId;
          };
          override = if influx.options != null then {
            matcher.id = "byFrameRefID";
            matcher.options = refId;
            properties = toProperties influx.options;
          } else null;
        }) (lib.toList g.influx);
    in {
      vizConfig.group = lib.mkDefault "timeseries";
      data.spec.queryOptions.interval = lib.mkOptionDefault "10s";
      data.spec.queries = map (q: q.panelQuery) queries;
      vizConfig.spec.fieldConfig.overrides = builtins.filter (o: o != null) (map (q: q.override) queries);
    }))
  ];
  options = let
    Query = lib.types.submodule ({ config, ... }:
      let
        agg = fn: column:
          if fn == null then ""
          else if fn == "last1" then ''
            |> sort(columns: ["_time"])
            |> last(column: ${fluxValue column})
          '' else if fn == "max1" then ''
            |> max(column: ${fluxValue column})
          '' else if fn == "count1" then ''
            |> count(column: ${fluxValue column})
          '' else if fn == "derivative" then ''
            |> window(every: v.windowPeriod)
            |> last(column: ${fluxValue column})
            |> window(every: inf)
            |> derivative(columns: [${fluxValue column}], unit: 1s, nonNegative: true)
          '' else ''
            |> aggregateWindow(column: ${fluxValue column}, every: v.windowPeriod, fn: ${fn}, createEmpty: ${fluxValue config.createEmpty})
          '';
        filters = lib.mapAttrsToList (field: values:
          ''|> filter(fn: (r) => ${fluxFilter field values})'');
      in {
      key = "Query";
      options = {
        bucket = lib.mkOption {
          type = with lib.types; nullOr str;
          default = null;
          description = "Bucket name (or null for default)";
        };
        filter = lib.mkOption {
          type = with lib.types; attrsOf (
            coercedTo str (s: { values = [s]; })
              (coercedTo (listOf str) (s: { values = s; })
                (submodule {
                  key = "Query.filter";
                  options = {
                    op = lib.mkOption {
                      type = lib.types.enum ["==" "!=" "=~" "!~"];
                      default = "==";
                    };
                    values = lib.mkOption {
                      type = with lib.types; coercedTo str (s: [s]) (listOf (oneOf [str literalExpressionType]));
                    };
                  };
                }))
          );
        };
        imports = lib.mkOption {
          type = with lib.types; listOf str;
          default = [];
        };
        fn = lib.mkOption {
          type = lib.types.nullOr (lib.types.enum ["derivative" "mean" "min" "max" "sum" "last" "last1" "max1"]);
        };
        createEmpty = lib.mkOption {
          type = lib.types.bool;
          default = false;
        };
        groupBy = lib.mkOption {
          default = [];
          type = lib.types.coercedTo lib.types.attrs (x: [x]) (lib.types.listOf (lib.types.submodule ({ config, ... }: {
            options = {
              pivot = lib.mkEnableOption "pivot before grouping";
              fn = lib.mkOption {
                type = lib.types.enum ["derivative" "sum" "mean" "max" "min" "count" "last" "last1" "max1" "count1"];
                default = "sum";
              };
              column = lib.mkOption {
                type = lib.types.str;
                default = "_value";
              };
              fields = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                default = [
                  "_measurement"
                  "_field"
                ];
              };
              expr = lib.mkOption {
                type = lib.types.str;
              };
            };
            config = {
              expr = lib.mkDefault (lib.optionalString config.pivot ''
                |> pivot(rowKey:["_time"], columnKey: ["_field"], valueColumn: "_value")
                |> drop(columns: ["_start", "_stop"])
              '' + ''
                |> group(columns: ${fluxValue (config.fields ++ ["_start" "_stop"])})
              '' + (agg config.fn config.column));
            };
          })));
        };
        pivot = lib.mkEnableOption "pivot";
        extra = lib.mkOption {
          type = lib.types.str;
          default = "";
          description = "Extra Flux expressions to append at the end of the query";
        };
        query = lib.mkOption {
          type = lib.types.str;
        };
        options = lib.mkOption {
          type = lib.types.nullOr dashboardFormat.type;
          default = null;
          description = "Option overrides for the results of this query";
        };
        panelQuery = lib.mkOption {
          type = lib.types.anything;
        };
      };
      config = {
        query = lib.mkDefault (
          lib.concatMapStrings (x: ''import ${fluxValue x}'' + "\n") config.imports + ''
            from (bucket: ${if config.bucket != null then (fluxValue config.bucket) else "v.defaultBucket"})
            |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
            ${lib.concatStringsSep "\n" (filters (extraInfluxFilter // config.filter))}
          '' + (agg config.fn "_value") + lib.concatMapStrings (g: g.expr) config.groupBy + lib.optionalString config.pivot ''
            |> pivot(rowKey:["_time"], columnKey: ["_field"], valueColumn: "_value")
            |> drop(columns: ["_start", "_stop"])
          '' + config.extra
        );
        panelQuery.spec = {
          query = {
            group = "influxdb";
            spec.query = config.query;
          };
        };
      };
    });
  in {
    influx = lib.mkOption {
      type = with lib.types; either Query (listOf Query);
      default = [];
    };
  };
}

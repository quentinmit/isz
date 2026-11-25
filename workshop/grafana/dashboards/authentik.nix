{ config, options, pkgs, lib, ... }:
{
  options = {
    panels = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        config.spec.data.spec.queryOptions.interval = lib.mkDefault config.isz.telegraf.interval.prometheus;
      });
    };
  };
  config.isz.grafana.dashboardsV2.authentik = {
    title = "authentik";
    variables = {
      outpost_proxy = {
        influx.predicate = ''r["_measurement"] == "prometheus" and r["_field"] == "authentik_outpost_connection" and r.outpost_type == "proxy"'';
        influx.tag = "outpost_name";
        spec.hide = "hideVariable";
      };
    };
    # Based on https://grafana.com/grafana/dashboards/14837-authentik/
    layout.kind = "RowsLayout";
    layout.spec.rows = [
      {
        spec.title = "authentik Core";
        spec.layout.kind = "GridLayout";
        spec.layout.spec.items = [
          { spec = {
              element.name = "flowplanner-time-by-flow";
              x = 0; y = 0; width = 17; height = 12;
            }; }
          { spec = {
              element.name = "task-status";
              x = 17; y = 0; width = 3; height = 6;
            }; }
          { spec = {
              element.name = "cached-policies";
              x = 17; y = 6; width = 3; height = 6;
            }; }
          { spec = {
              element.name = "connected-workers";
              x = 20; y = 5; width = 4; height = 3;
            }; }
          { spec = {
              element.name = "connected-outposts";
              x = 20; y = 5; width = 4; height = 3;
            }; }
          { spec = {
              element.name = "system-task-duration";
              x = 0; y = 12; width = 10; height = 16;
            }; }
          { spec = {
              element.name = "policyengine-execution-time-by-binding-type";
              x = 10; y = 12; width = 14; height = 8;
            }; }
          { spec = {
              element.name = "policyengine-execution-time-by-binding-target";
              x = 10; y = 20; width = 14; height = 8;
            }; }
        ];
      }
      {
        spec.title = "authentik Proxy Outpost $outpost_proxy";
        spec.repeat.mode = "variable";
        spec.repeat.value = "outpost_proxy";
        spec.layout.kind = "GridLayout";
        spec.layout.spec.items = [
          { spec = {
              element.name = "outpost-requests";
              x = 0; y = 0; width = 12; height = 8;
            }; }
          { spec = {
              element.name = "outpost-requests-unauthenticated";
              x = 12; y = 0; width = 12; height = 8;
            }; }
        ];
      }
    ];
    panels.flowplanner-time-by-flow = {
      spec.title = "FlowPlanner time by flow";
      influx.filter._measurement = "prometheus";
      influx.filter._field = ["authentik_flows_plan_time_sum" "authentik_flows_plan_time_count"];
      influx.fn = "derivative";
      influx.groupBy.fields = ["_field" "flow_slug"];
      influx.pivot = true;
      influx.extra = ''
        |> map(fn: (r) => ({flow_slug: r.flow_slug, _time: r._time, _value: r.authentik_flows_plan_time_sum/r.authentik_flows_plan_time_count}))
      '';
      spec.vizConfig.spec.fieldConfig.defaults = {
        unit = "s";
      };
    };
    panels.task-status = {
      spec.title = "Task status";
      spec.vizConfig.group = "piechart";
      prometheus = [
        {
          expr = "sum(increase(authentik_tasks_errors_total[$__range]))";
          legendFormat = "Failed";
          options.color = {
            mode = "fixed";
            fixedColor = "red";
          };
        }
        {
          expr = "sum(increase(authentik_tasks_total[$__range]))-sum(increase(authentik_tasks_errors_total[$__range]))";
          legendFormat = "Successful";
          options.color = {
            mode = "fixed";
            fixedColor = "green";
          };
        }
      ];
      spec.vizConfig.spec.options.pieType = "donut";
      spec.vizConfig.spec.fieldConfig.defaults = {
        displayName = "\${__field.labels.status}";
      };
    };
    panels.cached-policies = {
      spec.title = "Cached policies";
      spec.vizConfig.group = "piechart";
      influx = [
        {
          filter._measurement = "prometheus";
          filter._field = "authentik_policies_cached";
          fn = "last1";
          groupBy.fn = "sum";
        }
        # sum(authentik_models{namespace=~"$namespace",app="authentik_policies", model_name="policy"}) - authentik_policies_cached
      ];
      spec.vizConfig.spec.options.pieType = "donut";
      fields."authentik_policies_cached" = {
        displayName = "Cached policies";
      };
    };
    panels.connected-workers = {
      spec.title = "Connected Workers";
      spec.vizConfig.group = "stat";
      influx.filter._measurement = "prometheus";
      influx.filter._field = "authentik_admin_workers";
      influx.fn = "last";
      influx.groupBy.fn = "max";
      spec.vizConfig.spec.fieldConfig.defaults.mappings = [{
        type = "value";
        options."0".text = "None";
      }];
    };
    panels.connected-outposts = {
      spec.title = "Connected Outposts";
      spec.vizConfig.group = "stat";
      influx.filter._measurement = "prometheus";
      influx.filter._field = "authentik_outposts_connected";
      influx.fn = "last";
      influx.groupBy.fn = "sum";
      spec.vizConfig.spec.fieldConfig.defaults.mappings = [{
        type = "value";
        options."0".text = "None";
      }];
    };
    panels.system-task-duration = {
      spec.title = "System task duration";
      spec.vizConfig.group = "bargauge";
      greptime.rawSql = ''
        WITH sum_deltas AS (
          SELECT
            actor_name,
            queue_name,
            greptime_value,
            greptime_value
            - lag(greptime_value)
              over (partition by actor_name, app, host, queue_name, url order by greptime_timestamp)
            AS delta_value,
          FROM authentik_tasks_duration_milliseconds_sum
          WHERE $__timeFilter(greptime_timestamp)
        ), count_deltas AS (
          SELECT
            actor_name,
            queue_name,
            greptime_value,
            greptime_value
            - lag(greptime_value)
              over (partition by actor_name, app, host, queue_name, url order by greptime_timestamp)
            AS delta_value,
          FROM authentik_tasks_duration_milliseconds_count
          WHERE $__timeFilter(greptime_timestamp)
        ), sum AS (
          SELECT
            actor_name,
            queue_name,
            SUM(CASE WHEN delta_value >= 0 THEN delta_value ELSE greptime_value END) AS sum,
          FROM sum_deltas
          GROUP BY actor_name, queue_name
        ), count AS (
          SELECT
            actor_name,
            queue_name,
            SUM(CASE WHEN delta_value >= 0 THEN delta_value ELSE greptime_value END) AS count,
          FROM count_deltas
          GROUP BY actor_name, queue_name
        )
        SELECT
          now() AS greptime_timestamp,
          regexp_replace(actor_name, '^authentik\.', 'a.') AS actor_name,
          queue_name,
          "sum"."sum" / "count"."count" AS average_duration,
        FROM "sum" INNER JOIN "count" USING (actor_name, queue_name)
      '';
      spec.vizConfig.spec.fieldConfig.defaults = {
        color.mode = "thresholds";
        thresholds.mode = "absolute";
        thresholds.steps = [
          { value = null; color = "green"; }
          { value = 800000; color = "red"; }
        ];
        unit = "ms";
        displayName = "\${__field.labels.actor_name}";
      };
      spec.vizConfig.spec.options = {
        displayMode = "lcd";
        orientation = "horizontal";
      };
    };
    panels.policyengine-execution-time-by-binding-type = {
      spec.title = "PolicyEngine Execution time by binding type";
      influx.filter._measurement = "prometheus";
      influx.filter._field = ["authentik_policies_execution_time_sum" "authentik_policies_execution_time_count"];
      influx.fn = "derivative";
      influx.groupBy.fields = ["_field" "binding_target_type"];
      influx.pivot = true;
      influx.extra = ''
        |> map(fn: (r) => ({binding_target_type: r.binding_target_type, _time: r._time, _value: r.authentik_policies_execution_time_sum/r.authentik_policies_execution_time_count}))
      '';
      spec.vizConfig.spec.fieldConfig.defaults = {
        unit = "s";
      };
    };
    panels.policyengine-execution-time-by-binding-target = {
      spec.title = "PolicyEngine Execution time by binding target";
      influx.filter._measurement = "prometheus";
      influx.filter._field = ["authentik_policies_execution_time_sum" "authentik_policies_execution_time_count"];
      influx.fn = "derivative";
      influx.groupBy.fields = ["_field" "object_type"];
      influx.pivot = true;
      influx.extra = ''
        |> map(fn: (r) => ({object_type: r.object_type, _time: r._time, _value: r.authentik_policies_execution_time_sum/r.authentik_policies_execution_time_count}))
      '';
      spec.vizConfig.spec.fieldConfig.defaults = {
        unit = "s";
      };
    };
    panels.outpost-requests = {
      spec.title = "Outpost requests";
      influx.filter._measurement = "prometheus";
      influx.filter._field = "authentik_outpost_proxy_request_duration_seconds_count";
      influx.filter.outpost_name = "$outpost_proxy";
      influx.fn = "derivative";
      influx.groupBy.fields = ["host"];
      spec.vizConfig.spec.fieldConfig.defaults = {
        unit = "qps";
      };
    };
    panels.outpost-requests-unauthenticated = {
      spec.title = "Outpost requests (unauthenticated, but allow-listed)";
      influx.filter._measurement = "prometheus";
      influx.filter._field = "authentik_outpost_proxy_request_duration_seconds_count";
      influx.filter.outpost_name = "$outpost_proxy";
      influx.filter.user = "";
      influx.fn = "derivative";
      influx.groupBy.fields = ["host"];
      spec.vizConfig.spec.fieldConfig.defaults = {
        unit = "qps";
      };
    };
  };
}

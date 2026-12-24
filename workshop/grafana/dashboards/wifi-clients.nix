{ config, options, pkgs, lib, ... }:
{
  config.isz.grafana.dashboardsV2.wifi-clients = {
    title = "WiFi Clients";
    tags = [ "home" "wifi" ];
    layout.kind = "GridLayout";
    layout.spec.items = [
      { spec = {
          element.name = "clients-table";
          x = 0; y = 0; width = 24; height = 20;
        }; }
      { spec = {
          element.name = "tx-rate";
          x = 0; y = 20; width = 12; height = 11;
        }; }
      { spec = {
          element.name = "throughput";
          x = 12; y = 20; width = 12; height = 11;
        }; }
      { spec = {
          element.name = "logs";
          x = 0; y = 31; width = 24; height = 8;
        }; }
    ];
    panels = let
      interval = config.isz.telegraf.interval.mikrotik;
      leasesQuery = ''
        SELECT
          hostname,
          "mac-address",
          last_value(comment ORDER BY greptime_timestamp DESC) AS comment,
          last_value("active-address" ORDER BY greptime_timestamp DESC) AS "active-address",
        FROM mikrotik.":ip:dhcp-server:lease"
        WHERE $__timeFilter(greptime_timestamp)
        GROUP BY hostname, "mac-address"
      '';
    in {
      clients-table = {
        spec.title = "WiFi Clients";
        spec.vizConfig.group = "table";
        spec.vizConfig.spec.fieldConfig.defaults = {
          custom.filterable = true;
        };
        greptime = {
          queryType = "table";
          rawSql = ''
            WITH
              interfaces_raw AS (
                SELECT DISTINCT ON (hostname, name)
                  hostname,
                  name,
                  ssid,
                  band,
                  "master-interface"
                FROM mikrotik.":interface:wireless"
                WHERE $__timeFilter(greptime_timestamp)
                ORDER BY hostname, name, greptime_timestamp DESC
              ),
              interfaces AS (
                SELECT
                  i.hostname,
                  i.name,
                  i.ssid,
                  coalesce(i.band, m.band) AS band
                FROM interfaces_raw i
                LEFT JOIN interfaces_raw m ON m.name = i."master-interface"
              ),
              leases AS (
                ${leasesQuery}
              ),
              wireless AS (
                SELECT
                  r.*,
                  i.band,
                  i.ssid,
                FROM
                  (
                    SELECT
                      hostname,
                      interface,
                      "mac-address",
                      max(greptime_timestamp) AS "last-seen",
                      last_value("last-ip" ORDER BY greptime_timestamp DESC) AS "last-ip",
                      last_value("tx-rate-name" ORDER BY greptime_timestamp DESC) AS "tx-rate",
                      last_value("rx-rate-name" ORDER BY greptime_timestamp DESC) AS "rx-rate",
                      last_value("authentication-type" ORDER BY greptime_timestamp DESC) AS "authentication-type",
                      last_value("uptime-ns" ORDER BY greptime_timestamp DESC) AS "uptime",
                      last_value("signal-strength" ORDER BY greptime_timestamp DESC) AS "signal-strength",
                      last_value("tx-ccq" ORDER BY greptime_timestamp DESC) AS "tx-ccq",
                    FROM mikrotik.":interface:wireless:registration-table"
                    WHERE
                      $__timeFilter(greptime_timestamp)
                      AND rate IS NULL
                    GROUP BY hostname, interface, "mac-address"
                    ORDER BY hostname, interface, "last-seen" DESC
                  ) r
                LEFT JOIN interfaces i ON i.hostname == r.hostname AND i.name == r.interface
              ),
              wifi AS (
                SELECT
                    hostname,
                    interface,
                    "mac-address",
                    max(greptime_timestamp) AS "last-seen",
                    NULL AS "last-ip",
                    CONCAT(CAST(last_value("tx-rate" ORDER BY greptime_timestamp DESC)/1000000.0 AS STRING), 'Mbps') AS "tx-rate",
                    CONCAT(CAST(last_value("rx-rate" ORDER BY greptime_timestamp DESC)/1000000.0 AS STRING), 'Mbps') AS "rx-rate",
                    last_value("auth-type" ORDER BY greptime_timestamp DESC) AS "authentication-type",
                    last_value("uptime-ns" ORDER BY greptime_timestamp DESC) AS "uptime",
                    last_value(signal ORDER BY greptime_timestamp DESC) AS "signal-strength",
                    NULL AS "tx-ccq",
                    last_value("band" ORDER BY greptime_timestamp DESC) AS "band",
                    last_value("ssid" ORDER BY greptime_timestamp DESC) AS "ssid",
                  FROM mikrotik.":interface:wifi:registration-table"
                  WHERE
                    $__timeFilter(greptime_timestamp)
                  GROUP BY hostname, interface, "mac-address"
                  ORDER BY hostname, interface, "last-seen" DESC
              ),
              registrations AS (
                (SELECT * FROM wireless) UNION (SELECT * FROM wifi)
              )
            SELECT
              r.interface,
              r.band,
              r.ssid,
              r."last-seen",
              r."mac-address",
              r."last-ip",
              l."active-address",
              (l.comment IS NOT NULL) AS known,
              l.comment,
              r."rx-rate",
              r."tx-rate",
              r."authentication-type",
              r."tx-ccq",
              r."uptime",
              r."signal-strength"
            FROM
              registrations r
            LEFT JOIN leases l USING ("mac-address")
            ORDER BY r.hostname, interface, "last-seen" DESC, comment, "mac-address"
          '';
        };
        fields.last-seen.custom.width = 170;
        fields.interface.custom.width = 65;
        fields.band.custom.width = 100;
        fields.ssid.custom.width = 170;
        fields.mac-address = {
          custom.width = 150;
          links = [{
            url = ''/d/wifi-client/wifi-client?orgId=1&var-macaddress=''${__value.text}'';
          }];
        };
        fields.comment.custom.width = 294;
        fields.known = {
          custom.cellOptions = {
            mode = "basic";
            type = "color-background";
          };
          custom.width = 59;
        };
        fields.active-address.custom.width = 120;
        fields.signal-strength = {
          unit = "dBm";
          custom.width = 90;
        };
        fields.tx-ccq = {
          custom.width = 75;
          unit = "percent";
          color.mode = "thresholds";
          thresholds.mode = "absolute";
          thresholds.steps = [
            { value = null; color = "red"; }
            { value = 50; color = "#EAB839"; }
            { value = 90; color = "green"; }
          ];
          custom.cellOptions.type = "color-text";
        };
        fields.last-ip.custom.width = 120;
        fields.uptime = {
          unit = "ns";
          custom.width = 80;
        };
        fields.encryption.custom.width = 81;
        fieldOrder = [
          "last-seen"
          "interface"
          "band"
          "ssid"
          "mac-address"
          "comment"
          "known"
          "active-address"
          "signal-strength"
          "tx-ccq"
          "last-ip"
          "uptime"
          "tx-rate"
          "rx-rate"
          "authentication-type"
        ];
      };
      tx-rate = {
        spec.title = "TX Rate";
        spec.data.spec.queryOptions.interval = interval;
        spec.vizConfig.spec.options = {
          tooltip.mode = "multi";
          tooltip.sort = "desc";
          legend.showLegend = false;
        };
        spec.vizConfig.spec.fieldConfig.defaults = {
          displayName = ''''${__field.labels.interface} ''${__field.labels.mac-address} ''${__field.labels.comment}'';
          unit = "bps";
          links = [{
            title = "Show details";
            url = ''/d/wifi-client/wifi-client?orgId=1&var-macaddress=''${__field.labels.mac-address}'';
          }];
        };
        greptime.rawSql = ''
          WITH
            leases AS (${leasesQuery}),
            rates AS (
              (
                SELECT
                  hostname,
                  interface,
                  "mac-address",
                  greptime_timestamp AS "time",
                  mean("tx-rate") RANGE '$__interval' FILL NULL AS "tx-rate",
                FROM
                  mikrotik.":interface:wireless:registration-table"
                WHERE
                  $__timeFilter(greptime_timestamp)
                  AND rate IS NULL
                ALIGN '$__interval' BY (hostname, interface, "mac-address")
                ORDER BY time ASC
              ) UNION (
                  SELECT
                    hostname,
                    interface,
                    "mac-address",
                    greptime_timestamp AS "time",
                    mean("tx-rate") RANGE '$__interval' FILL NULL AS "tx-rate",
                  FROM
                    mikrotik.":interface:wifi:registration-table"
                  WHERE
                    $__timeFilter(greptime_timestamp)
                  ALIGN '$__interval' BY (hostname, interface, "mac-address")
                  ORDER BY time ASC
              )
            )
          SELECT
            r.hostname,
            r.interface,
            "mac-address",
            l.comment,
            r."time",
            r."tx-rate"
          FROM rates r
          LEFT JOIN leases l USING ("mac-address")
        '';
      };
      throughput = {
        spec.title = "Throughput";
        spec.data.spec.queryOptions.interval = interval;
        spec.vizConfig.spec.options = {
          tooltip.mode = "multi";
          tooltip.sort = "desc";
          legend.showLegend = false;
        };
        spec.vizConfig.spec.fieldConfig.defaults = {
          displayName = ''''${__field.name} ''${__field.labels.interface} ''${__field.labels.comment}'';
          unit = "Bps";
          custom.axisLabel = "in (-) / out (+)";
          custom.scaleDistribution.type = "symlog";
          custom.scaleDistribution.log = 10;
          links = [{
            title = "Show details";
            url = ''/d/wifi-client/wifi-client?orgId=1&var-macaddress=''${__field.labels.mac-address}'';
          }];
        };
        fields.rx-bytes.custom.transform = "negative-Y";
        greptime.rawSql = ''
          WITH
            leases AS (${leasesQuery}),
            rates AS (
            (
              SELECT DISTINCT ON (hostname, interface, "mac-address", date_bin(interval '$__interval', greptime_timestamp))
                hostname,
                interface,
                "mac-address",
                greptime_timestamp AS "time",
                date_bin(interval '$__interval', greptime_timestamp) AS time_bucket,
                "tx-bytes",
                "rx-bytes",
              FROM
                mikrotik.":interface:wireless:registration-table"
              WHERE
                $__timeFilter(greptime_timestamp)
                AND rate IS NULL
              ORDER BY hostname, interface, "mac-address", date_bin(interval '$__interval', greptime_timestamp), greptime_timestamp DESC
            ) UNION (
              SELECT DISTINCT ON (hostname, interface, "mac-address", date_bin(interval '$__interval', greptime_timestamp))
                hostname,
                interface,
                "mac-address",
                greptime_timestamp AS "time",
                date_bin(interval '$__interval', greptime_timestamp) AS time_bucket,
                "tx-bytes",
                "rx-bytes",
              FROM
                mikrotik.":interface:wifi:registration-table"
              WHERE
                $__timeFilter(greptime_timestamp)
              ORDER BY hostname, interface, "mac-address", date_bin(interval '$__interval', greptime_timestamp), greptime_timestamp DESC
            )
            ),
            rates2 AS (
              SELECT
                hostname,
                interface,
                "mac-address",
                time,
                time_bucket,
                time - lag("time") over (partition by hostname, interface, "mac-address" order by time) AS delta_time,
                "tx-bytes" - lag("tx-bytes") over (partition by hostname, interface, "mac-address" order by time) AS "delta_tx-bytes",
                "rx-bytes" - lag("rx-bytes") over (partition by hostname, interface, "mac-address" order by time) AS "delta_rx-bytes",
              FROM rates
            ),
            grid AS (
              SELECT
                hostname,
                interface,
                "mac-address",
                unnest(generate_series(
                  min(time_bucket),
                  max(time_bucket),
                  interval '$__interval'
                )) AS time_bucket
              FROM rates2
              GROUP BY hostname, interface, "mac-address"
            )
          SELECT
            r.hostname,
            r.interface,
            r."mac-address",
            "comment",
            coalesce("time", time_bucket) AS time,
            CASE WHEN "delta_tx-bytes" < 0 THEN NULL ELSE "delta_tx-bytes" / arrow_cast(delta_time, 'Float64')*1e9 END AS "tx-bytes",
            CASE WHEN "delta_rx-bytes" < 0 THEN NULL ELSE "delta_rx-bytes" / arrow_cast(delta_time, 'Float64')*1e9 END AS "rx-bytes",
          FROM grid
          LEFT JOIN rates2 r USING (hostname, interface, "mac-address", time_bucket)
          LEFT JOIN leases USING (hostname, "mac-address")
        '';
      };
      logs = {
        spec.title = "Recent Logs";
        spec.vizConfig.group = "logs";
        spec.data.spec.queries = [{
          spec.query.group = "loki";
          spec.query.spec.expr = ''
            {source_type="mikrotik", topic="wireless"}
            | json message="message"
            | regexp `(?P<macaddress>(?:[0-9A-F]{2}:){5}[0-9A-F]{2})`
            | line_format `{{if .name}}{{.name}}{{else}}{{.topic}}{{if and (ne .subtopic "<null>") (ne .subtopic "")}},{{.subtopic}}{{end}}{{end}} {{or .message __line__}}`
            | drop message,detected_level,service_name,subtopic="<null>",timestamp_end,__error__,__error_details__
          '';
          spec.query.spec.queryType = "range";
        }];
        spec.vizConfig.spec.options.showTime = true;
      };
    };
  };
  config.isz.grafana.dashboardsV2.wifi-client = {
    title = "WiFi Client";
    variables = {
      macaddress = {
        spec.query = {
          datasource.name = "greptimedb";
          group = "info8cc-greptimedb-datasource";
          spec.editorType = "sql";
          spec.queryType = "table";
          # N.B. https://github.com/GreptimeTeam/greptimedb/issues/11477
          spec.rawSql = ''
            WITH leases AS (
              SELECT
                "mac-address",
                LAST_VALUE(comment ORDER BY greptime_timestamp) AS comment,
                MAX(status != 'waiting') AS active,
              FROM
              mikrotik.":ip:dhcp-server:lease"
              WHERE
                $__timeFilter(greptime_timestamp)
              GROUP BY "mac-address"
            ), registrations AS (
              (
                SELECT DISTINCT
                  "mac-address",
                  TRUE AS active,
                FROM
                  mikrotik.":interface:wireless:registration-table"
                WHERE
                  $__timeFilter(greptime_timestamp)
              ) UNION DISTINCT (
                SELECT DISTINCT
                  "mac-address",
                  TRUE AS active,
                FROM
                  mikrotik.":interface:wifi:registration-table"
                WHERE
                  $__timeFilter(greptime_timestamp)
              )
            ), hosts AS (
              SELECT DISTINCT
                "mac-address",
                TRUE AS active
              FROM
                mikrotik.":interface:bridge:host"
              WHERE
                $__timeFilter(greptime_timestamp)
            )
            SELECT
              CONCAT(
              CASE
                WHEN r.active THEN 'WiFi'
                WHEN l.active THEN 'DHCP'
                ELSE 'Ethernet'
              END,
              ' ',
              COALESCE(r."mac-address", l."mac-address", h."mac-address"),
              nvl2(comment, CONCAT(' - ', comment), ''')
              ) AS value
            FROM
              hosts h
              FULL OUTER JOIN leases l USING ("mac-address")
              FULL OUTER JOIN registrations r USING ("mac-address")
            WHERE
              r.active OR l.active OR h.active
            ORDER BY r.active, l.active, comment, r."mac-address", l."mac-address", h."mac-address"
          '';
        };
        spec.label = "MAC address";
        spec.regex = ''/^(?<text>[^ ]+ (?<value>[^ ]+).*)/'';
        spec.includeAll = false;
      };
      src_ips = {
        spec.query = {
          datasource.name = "greptimedb";
          group = "info8cc-greptimedb-datasource";
          spec.editorType = "sql";
          spec.queryType = "table";
          spec.rawSql = ''
            SELECT DISTINCT
              src
            FROM
              netflow.netflow_raw
            WHERE
                in_src_mac= lower(''${macaddress:sqlstring})
                AND $__timeFilter(greptime_timestamp)
          '';
        };
        spec.label = "Source IPs";
        spec.multi = true;
        spec.includeAll = true;
        spec.hide = "inControlsMenu";
      };
      interface = {
        spec.query = {
          datasource.name = "greptimedb";
          group = "info8cc-greptimedb-datasource";
          spec.editorType = "sql";
          spec.queryType = "table";
          spec.rawSql = ''
            WITH network_hosts AS (
              SELECT DISTINCT
                split_part(hostname, '.', 1) AS hostname
              FROM mikrotik.":system:resource"
              WHERE $__timeFilter(greptime_timestamp)
              UNION DISTINCT
              SELECT DISTINCT
                split_part(hostname, '.', 1) AS hostname
              FROM mikrotik.swos
              WHERE $__timeFilter(greptime_timestamp)
            ), interfaces AS (
              SELECT DISTINCT
                hostname,
                interface,
                split_part(
                  split_part(interface, ' ', -1),
                  '.', 1
                ) AS interface_hostname
              FROM mikrotik.":interface:bridge:host"
              WHERE
                "mac-address" = ''${macaddress:sqlstring}
                AND $__timeFilter(greptime_timestamp)
              UNION DISTINCT
              SELECT DISTINCT
                hostname,
                "if-name" AS interface,
                split_part(
                  split_part("if-name", ' ', -1),
                  '.', 1
                ) AS interface_hostname
              FROM mikrotik."swos-hosts"
              WHERE
                "mac-address" = ''${macaddress:sqlstring}
                AND $__timeFilter(greptime_timestamp)
            )
            SELECT DISTINCT
              CONCAT(
                interfaces.hostname,
                ' ',
                interface,
              )
            FROM interfaces
            LEFT JOIN network_hosts ON interfaces.interface_hostname = network_hosts.hostname
            WHERE network_hosts.hostname IS NULL
          '';
        };
        spec.label = "Interfaces";
        spec.multi = true;
        spec.includeAll = true;
        spec.hide = "inControlsMenu";
      };
    };
    annotations = [{
      spec.enable = true;
      spec.name = "Wireless logs";
      spec.query = {
        datasource.name = config.isz.grafana.datasources.loki.uid;
        group = config.isz.grafana.datasources.loki.type;
      };
      spec.legacyOptions = {
        expr = ''
          {source_type="mikrotik",topic="wireless",level!="debug"} |~ `(?i)''${macaddress}` | json | line_format `{{or .message __line__}}`
        '';
        tagKeys = "host,level";
      };
    }];
    links = [
      {
        tags = ["wifi"];
        type = "dashboards";
      }
    ];
    layout.kind = "TabsLayout";
    layout.spec.tabs = let
      wifiTab = {
        spec.title = "WiFi";
        spec.layout.kind = "GridLayout";
        spec.layout.spec.items = [
          { spec = {
              element.name = "lease-info";
              x = 0; y = 0; width = 20; height = 3;
            }; }
          { spec = {
              element.name = "wireless-rate";
              x = 0; y = 3; width = 10; height = 8;
            }; }
          { spec = {
              element.name = "throughput";
              x = 10; y = 3; width = 10; height = 8;
            }; }
          { spec = {
              element.name = "rssi-at-rate";
              x = 0; y = 11; width = 10; height = 8;
            }; }
          { spec = {
              element.name = "tx-ccq";
              x = 10; y = 11; width = 10; height = 8;
            }; }
          { spec = {
              element.name = "outgoing-traffic";
              x = 0; y = 19; width = 10; height = 8;
            }; }
          { spec = {
              element.name = "logs";
              x = 0; y = 27; width = 20; height = 8;
            }; }
          { spec = {
              element.name = "stats";
              x = 20; y = 0; width = 4; height = 36;
            }; }
        ];
      };
      connectionsTab = {
        spec.title = "Connections";
        spec.layout.kind = "GridLayout";
        spec.layout.spec.items = [
          { spec = {
            element.name = "dns-requests";
            x = 0; y = 0; width = 24; height = 12;
          }; }
          { spec = {
            element.name = "interfaces";
            x = 0; y = 12; width = 24; height = 12;
          }; }
        ];
      };
      interfaceTab = {
        spec.title = "Interface";
        spec.layout.kind = "RowsLayout";
        spec.layout.spec.rows = [
          {
            spec.title = "\${interface}";
            spec.repeat = {
              mode = "variable";
              value = "interface";
            };
            spec.variables = [
              {
                kind = "QueryVariable";
                spec.name = "hostname";
                spec.hide = "hideVariable";
                spec.query = {
                  group = "info8fcc-greptimedb-datasource";
                  datasource.name = "greptimedb";
                  spec.editorType = "sql";
                  spec.queryType = "table";
                  spec.rawSql = ''
                    SELECT split_part(''${interface:sqlstring}, ' ', 1)
                  '';
                };
              }
              {
                kind = "QueryVariable";
                spec.name = "if_name";
                spec.hide = "hideVariable";
                spec.query = {
                  group = "info8fcc-greptimedb-datasource";
                  datasource.name = "greptimedb";
                  spec.editorType = "sql";
                  spec.queryType = "table";
                  spec.rawSql = ''
                    SELECT substr(''${interface:sqlstring}, strpos(''${interface:sqlstring}, ' ')+1)
                  '';
                };
              }
            ];
            spec.layout.kind = "AutoGridLayout";
            spec.layout.spec.maxColumnCount = 1;
            spec.layout.spec.rowHeightMode = "custom";
            spec.layout.spec.rowHeight = 400;
            spec.layout.spec.items = [
              {
                spec.element.name = "interface-bytes";
              }
              {
                spec.element.name = "interface-packets";
              }
              {
                spec.element.name = "interface-errors";
              }
            ];
          }
        ];
      };
    in [
      wifiTab
      connectionsTab
      interfaceTab
    ];
    panels = let
      interval = config.isz.telegraf.interval.mikrotik;
      nfInterval = config.isz.telegraf.interval.netflow;
      regTables = args: [
        ({
          table = ":interface:wireless:registration-table";
          filter.rate.values = [null];
        } // args)
        ({ table = ":interface:wifi:registration-table"; } // args)
      ];
    in {
      lease-info = {
        spec.title = "";
        spec.vizConfig.group = "table";
        greptime.queryType = "table";
        greptime.database = "mikrotik";
        greptime.table = ":ip:dhcp-server:lease";
        greptime.filter.mac-address = "\${macaddress}";
        greptime.fn = "last1";
        greptime.tags = [
          "hostname"
          "mac-address"
        ];
        greptime.fields = [
          "comment"
          "status"
          "active-address"
          {
            expression = ''greptime_timestamp - arrow_cast("last-seen-ns", 'Duration(ns)')'';
            name = "last-seen";
          }
          {
            expression = ''greptime_timestamp + arrow_cast("expires-after-ns", 'Duration(ns)')'';
            name = "expires-at";
          }
          "host-name"
          "active-client-id"
          "blocked"
          "disabled"
          "dynamic"
          "active-mac-address"
          "active-server"
          "class-id"
          "radius"
        ];
        fields.comment.custom.width = 200;
        fields._time.custom.width = 160;
        fields.status.custom.width = 75;
        fields.active-address.custom.width = 125;
        fields.address.custom.width = 125;
        fields.blocked.custom.width = 75;
        fields.disabled.custom.width = 75;
        fields.dynamic.custom.width = 75;
        fields.radius.custom.width = 75;
        fields.last-seen.unit = "dateTimeFromNow";
        fields.expires-at.unit = "dateTimeFromNow";
        fieldOrder = [
          "comment"
          "_time"
          "status"
          "active-address"
          "last-seen"
          "expires-at"
          "host-name"
          "active-client-id"
        ];
      };
      wireless-rate = {
        spec.title = "Wireless Rate";
        spec.vizConfig.spec.options.tooltip.mode = "multi";
        spec.data.spec.queryOptions.interval = interval;
        spec.vizConfig.spec.fieldConfig.defaults = {
          custom.axisLabel = "rx (-) / tx (+)";
          unit = "bps";
          displayName = "\${__field.labels.interface} \${__field.labels.mac-address}";
        };
        fields.rx-rate.custom.transform = "negative-Y";
        greptime = regTables {
          database = "mikrotik";
          tags = [
            "hostname"
            "interface"
            "mac-address"
          ];
          fields = [
            "tx-rate"
            "rx-rate"
          ];
          filter.mac-address = "\${macaddress}";
          fn = "mean";
        };
      };
      throughput = {
        spec.title = "Throughput";
        spec.vizConfig.spec.options.tooltip.mode = "multi";
        spec.data.spec.queryOptions.interval = interval;
        spec.vizConfig.spec.fieldConfig.defaults = {
          custom.axisLabel = "in (-) / out (+)";
          custom.fillOpacity = 10;
          custom.scaleDistribution = {
            type = "symlog";
            linearThreshold = 10;
            log = 10;
          };
          unit = "Bps";
          displayName = "\${__field.labels.interface} \${__field.labels.mac-address}";
        };
        fields.rx-bytes.custom.transform = "negative-Y";
        greptime = regTables {
          database = "mikrotik";
          tags = [
            "hostname"
            "interface"
            "mac-address"
          ];
          fields = [
            "tx-bytes"
            "rx-bytes"
          ];
          filter.mac-address = "\${macaddress}";
          fn = "derivative";
        };
      };
      rssi-at-rate = {
        spec.title = "Signal Strength at Rate";
        spec.vizConfig.spec.options.tooltip.mode = "multi";
        spec.data.spec.queryOptions.interval = interval;
        spec.vizConfig.spec.fieldConfig.defaults = {
          unit = "dBm";
          displayName = "\${__field.labels.rate}";
        };
        greptime.rawSql = ''
          WITH
            adjusted AS (
              SELECT
                greptime_timestamp - arrow_cast("strength-at-rates-age-ns", 'Duration(ns)') AS greptime_timestamp,
                rate,
                "strength-at-rates",
              FROM
                mikrotik.":interface:wireless:registration-table"
              WHERE
                ($__timeFilter(greptime_timestamp))
                AND ("mac-address" = '${"\${macaddress}"}')
                AND ("rate" IS NOT NULL)
            ),
            aggregated AS (
              SELECT
                rate,
                date_bin('$__interval', greptime_timestamp) AS greptime_timestamp,
                mean("strength-at-rates") AS "strength-at-rates",
              FROM
                adjusted
              GROUP BY 1, 2
            ),
            tags AS (
              SELECT DISTINCT
                rate
              FROM
                adjusted
            ),
            grid AS (
              SELECT
                unnest(generate_series(
                  min(greptime_timestamp),
                  max(greptime_timestamp),
                  interval '$__interval'
                )) AS greptime_timestamp
              FROM aggregated
            )
          -- TODO: Use `FILL NULL` when https://github.com/GreptimeTeam/greptimedb/issues/5839 is fixed
          SELECT
            rate,
            greptime_timestamp,
            "strength-at-rates"
          FROM
            grid
            CROSS JOIN tags
            LEFT JOIN aggregated USING (rate, greptime_timestamp)
        '';
      };
      tx-ccq = {
        spec.title = "TX CCQ";
        spec.data.spec.queryOptions.interval = interval;
        spec.vizConfig.spec.fieldConfig.defaults = {
          unit = "percent";
        };
        greptime.database = "mikrotik";
        greptime.table = ":interface:wireless:registration-table";
        greptime.tags = [
          "hostname"
          "interface"
          "mac-address"
        ];
        greptime.fields = [
          "tx-ccq"
        ];
        greptime.filter.mac-address = "\${macaddress}";
        greptime.filter.rate.values = [null];
        greptime.fn = "mean";
      };
      outgoing-traffic = {
        spec.title = "Outgoing traffic";
        spec.data.spec.queryOptions.interval = nfInterval;
        spec.vizConfig.spec.fieldConfig.defaults = {
          unit = "Bps";
        };
        greptime.rawSql = ''
          SELECT
            source,
            in_snmp,
            out_snmp,
            in_interface,
            out_interface,
            ip_version,
            protocol,

            src,
            greptime_timestamp,
            (sum(in_bytes) RANGE '$__interval' FILL NULL)/cast(arrow_cast(interval '$__interval', 'Duration(s)') AS float64) AS in_bytes
          FROM
            netflow.netflow_raw
          WHERE
            $__timeFilter(greptime_timestamp)
            AND "in_src_mac" = lower('${"\${macaddress}"}')
            AND ip_version = 'IPv4'
            AND next_hop != '0.0.0.0'
          ALIGN '$__interval' BY (
            source,
            in_snmp,
            out_snmp,
            in_interface,
            out_interface,
            ip_version,
            protocol,

            src
          )
        '';
      };
      stats = {
        spec.title = "Stats";
        spec.vizConfig.group = "stat";
        spec.vizConfig.spec.options.text = {
          titleSize = 18;
          valueSize = 20;
        };
        spec.vizConfig.spec.options.orientation = "horizontal";
        spec.vizConfig.spec.fieldConfig.defaults = {
          color.mode = "palette-classic";
          displayName = "\${__field.name}";
        };
        spec.data.spec.queryOptions.interval = interval;
        greptime.database = "mikrotik";
        greptime.table = ":interface:wireless:registration-table";
        greptime.filter.mac-address = "\${macaddress}";
        greptime.filter.rate.values = [null];
        greptime.fn = "mean";
        greptime.tags = [
          "hostname"
          "mac-address"
        ];
        greptime.fields = [
          "last-activity-ns"
          "p-throughput"
          "rx-bytes"
          "rx-frame-bytes"
          "rx-frames"
          "rx-hw-frame-bytes"
          "rx-hw-frames"
          "rx-packets"
          "rx-rate"
          "signal-strength"
          "signal-strength-ch0"
          "signal-strength-ch1"
          "signal-strength-ch2"
          "signal-strength-rate"
          "signal-to-noise"
          #"strength-at-rates"
          #"strength-at-rates-age-ns"
          "tx-bytes"
          "tx-ccq"
          "tx-frame-bytes"
          "tx-frames"
          "tx-frames-timed-out"
          "tx-hw-frame-bytes"
          "tx-hw-frames"
          "tx-packets"
          "tx-rate"
          "uptime-ns"
        ];
        fields.last-activity-ns.unit = "ns";
        fields.p-throughput.unit = "Kbits";
        fields.rx-bytes.unit = "bytes";
        fields.rx-frame-bytes.unit = "bytes";
        fields.rx-hw-frame-bytes.unit = "bytes";
        fields.rx-rate.unit = "bps";
        fields.signal-strength.unit = "dBm";
        fields.signal-strength-rate.unit = "bps";
        fields.signal-strength-ch0.unit = "dBm";
        fields.signal-strength-ch1.unit = "dBm";
        fields.signal-strength-ch2.unit = "dBm";
        fields.signal-to-noise.unit = "dB";
        #fields.strength-at-rates.unit = "dBm";
        #fields.strength-at-rates-age-ns.unit = "ns";
        fields.tx-bytes.unit = "bytes";
        fields.tx-ccq.unit = "percent";
        fields.tx-frame-bytes.unit = "bytes";
        fields.tx-hw-frame-bytes.unit = "bytes";
        fields.tx-rate.unit = "bps";
        fields.uptime-ns.unit = "ns";
      };
      logs = {
        spec.title = "Recent Logs";
        spec.vizConfig.group = "logs";
        spec.data.spec.queries = [{
          spec.query.group = "loki";
          spec.query.spec.expr = ''
            {source_type="mikrotik"}
            |~ `(?i)''${macaddress}`
            | json message="message"
            | line_format `{{if .name}}{{.name}}{{else}}{{.topic}}{{if and (ne .subtopic "<null>") (ne .subtopic "")}},{{.subtopic}}{{end}}{{end}} {{or .message __line__}}`
            | drop message,detected_level,service_name,subtopic="<null>",timestamp_end,__error__,__error_details__
          '';
          spec.query.spec.queryType = "range";
        }];
        spec.vizConfig.spec.options.showTime = true;
      };
      dns-requests = {
        spec.title = "DNS Requests";
        spec.vizConfig.group = "table";
        spec.data.spec.queries = [
          {
            spec.refId = "queries";
            spec.hidden = true;
            spec.query.group = "loki";
            spec.query.spec.maxLines = 5000;
            spec.query.spec.expr = ''
              {source_type="mikrotik", topic="dns"}
              |~ "^query from "
              | regexp "query from (?<srcip>.+): #\\d+ (?<query>\\S+) (?<rrtype>\\S+)"
              | srcip =~ "''${src_ips}"
            '';
            spec.query.spec.queryType = "range";
          }
          {
            spec.refId = "responses";
            spec.hidden = true;
            spec.query.group = "loki";
            spec.query.spec.maxLines = 5000;
            spec.query.spec.expr = ''
              {source_type="mikrotik", topic="dns"}
              |~ "^done query"
              | regexp "done query: #\\d+ (?<query>\\S+) (?<response>\\S+)$"
              | regexp "done query: #\\d+ (?<status>dns name does not exist|dns name exists, but no appropriate record)$"
              | label_format status="{{if eq .status \"dns name does not exist\"}}NXDOMAIN{{else if or .query (eq .status \"dns name exists, but no appropriate record\")}}NOERROR{{end}}"
            '';
            spec.query.spec.queryType = "range";
          }
          {
            spec.refId = "A";
            spec.hidden = false;
            spec.query.group = "__expr__";
            spec.query.datasource.name = "__expr__";
            spec.query.spec.type = "sql";
            spec.query.spec.expression = ''
              WITH q AS (
                SELECT
                  time,
                  labels->>"$.queryid" AS queryid,
                  labels->>"$.srcip" AS srcip,
                  labels->>"$.query" AS query,
                  labels->>"$.rrtype" AS rrtype
                FROM
                  queries
              )
              SELECT
              q.*, coalesce(r.status, ''') AS status, coalesce(r.response, ''') AS response
              FROM q
              LEFT JOIN (
                SELECT
                  labels->>"$.queryid" AS queryid,
                  labels->>"$.response" AS response,
                  labels->>"$.status" AS status
                FROM responses
              ) r USING (queryid)
            '';
          }
        ];
      };
      interfaces = {
        spec.title = "Interfaces";
        spec.vizConfig.group = "table";
        greptime = [
          {
            queryType = "table";
            database = "mikrotik";
            table = ":interface:bridge:host";
            fn = "last1";
            tags = [
              "hostname"
              "interface"
            ];
            filter.mac-address = "\${macaddress}";
          }
          {
            queryType = "table";
            database = "mikrotik";
            table = "swos-hosts";
            fn = "last1";
            tags = [
              "hostname"
              {
                expression = ''"if-name"'';
                name = "interface";
              }
            ];
            filter.mac-address = "\${macaddress}";
          }
        ];
        spec.data.spec.transformations = [
          { group = "merge"; }
        ];
      };
      interface-bytes = {
        spec.title = "Traffic (Bytes)";
        spec.data.spec.queryOptions.interval = interval;
        greptime = [
          {
            database = "mikrotik";
            table = ":interface";
            tags = [];
            fields = [
              "rx-byte"
              "tx-byte"
              "fp-rx-byte"
              "fp-tx-byte"
            ];
            filter.hostname = "\${hostname}";
            filter.name = "\${if_name}";
            fn = "derivative";
          }
          {
            database = "mikrotik";
            table = "swos-interfaces";
            tags = [];
            fields = [
              "rx-bytes"
              "tx-bytes"
            ];
            filter.hostname = "\${hostname}";
            filter."if-name" = "\${if_name}";
            fn = "derivative";
          }
        ];
        spec.vizConfig.spec.options.tooltip.mode = "multi";
        spec.vizConfig.spec.options.legend.displayMode = "table";
        spec.vizConfig.spec.options.legend.calcs = [
          "min"
          "max"
          "mean"
          "lastNotNull"
        ];
        spec.vizConfig.spec.fieldConfig.defaults.unit = "Bps";
        spec.vizConfig.spec.fieldConfig.defaults.custom.scaleDistribution = {
          type = "symlog";
          log = 10;
        };
      };
      interface-packets = {
        spec.title = "Traffic (Packets)";
        spec.data.spec.queryOptions.interval = interval;
        greptime = [
          {
            database = "mikrotik";
            table = ":interface";
            tags = [];
            fields = [
              "rx-packet"
              "tx-packet"
              "fp-rx-packet"
              "fp-tx-packet"
            ];
            filter.hostname = "\${hostname}";
            filter.name = "\${if_name}";
            fn = "derivative";
          }
          {
            database = "mikrotik";
            table = "swos-interfaces";
            tags = [];
            fields = [
              "rx-packets"
              "tx-packets"
            ];
            filter.hostname = "\${hostname}";
            filter."if-name" = "\${if_name}";
            fn = "derivative";
          }
        ];
        spec.vizConfig.spec.options.tooltip.mode = "multi";
        spec.vizConfig.spec.options.legend.displayMode = "table";
        spec.vizConfig.spec.options.legend.calcs = [
          "min"
          "max"
          "mean"
          "lastNotNull"
        ];
        spec.vizConfig.spec.fieldConfig.defaults.unit = "pps";
        spec.vizConfig.spec.fieldConfig.defaults.custom.scaleDistribution = {
          type = "symlog";
          log = 10;
        };
      };
      interface-errors = {
        spec.title = "Errors";
        spec.data.spec.queryOptions.interval = interval;
        greptime = [
          {
            database = "mikrotik";
            table = ":interface";
            tags = [];
            fields = [
              "rx-error"
              "tx-error"
            ];
            filter.hostname = "\${hostname}";
            filter.name = "\${if_name}";
            fn = "derivative";
          }
          {
            database = "mikrotik";
            table = ":interface:ethernet";
            tags = [];
            fields = [
              "rx-error-events"
              "rx-fcs-error"
              "rx-align-error"
              "rx-length-error"
              "tx-drop"
              "tx-underrun"
              "tx-collision"
              "tx-late-collision"
              "tx-excessive-collision"
            ];
            filter.hostname = "\${hostname}";
            filter.name = "\${if_name}";
            filter."link-mode".values = [null];
            fn = "derivative";
          }
          {
            database = "mikrotik";
            table = "swos-interfaces";
            tags = [];
            fields = [
              "rx-total-error"
              "rx-fcs-error"
              "rx-align-error"
              "rx-runt"
              "rx-fragment"
              "rx-too-long"
              "rx-overflow"
              "tx-total-error"
              "tx-underrun"
              "tx-too-long"
              "tx-collision"
              "tx-late-collision"
              "tx-excessive-collision"
            ];
            # TODO: Ethernet error counters
            filter.hostname = "\${hostname}";
            filter."if-name" = "\${if_name}";
            fn = "derivative";
          }
        ];
        spec.vizConfig.spec.options.tooltip.mode = "multi";
        spec.vizConfig.spec.options.legend.displayMode = "table";
        spec.vizConfig.spec.options.legend.calcs = [
          "min"
          "max"
          "mean"
          "lastNotNull"
        ];
        spec.vizConfig.spec.fieldConfig.defaults.unit = "pps";
        spec.vizConfig.spec.fieldConfig.defaults.custom.scaleDistribution = {
          type = "symlog";
          log = 10;
        };
      };
    };
  };
}

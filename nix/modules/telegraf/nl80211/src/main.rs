// SPDX-License-Identifier: MIT

use std::{collections::HashMap, process::ExitCode};

use log::{error, warn, info, debug, trace};
use pretty_env_logger;
use itertools::Itertools;
use futures_util::stream::TryStreamExt;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use wl_nl80211::{Nl80211Attr, Nl80211Command, Nl80211Error, Nl80211Handle, Nl80211InterfaceType, Nl80211RateInfo};
use influxdb2::models::{DataPoint, FieldValue, WriteDataPoint, data_point::{DataPointBuilder, DataPointError}};



#[tokio::main(flavor = "current_thread")]
async fn main() -> Result<(), Nl80211Error> {
    pretty_env_logger::init();

    run_loop().await
}

async fn run_loop() -> Result<(), Nl80211Error> {
    let mut stdin = tokio::io::stdin();
    let mut stdout = tokio::io::stdout();

    let (connection, handle, _) = wl_nl80211::new_connection().unwrap();
    tokio::spawn(connection);

    loop {
        let mut buf = [0; 1];
        if let Err(_) = stdin.read(&mut buf).await {
            return Ok(());
        }

        for interface in get_interfaces(&handle).await? {
            debug!("interface {interface:?}");
            let mut buf = Vec::new();
            if let Ok(p) = interface.interface_datapoint() {
                p.write_data_point_to(&mut buf).unwrap();
            }
            for p in interface.station_dump(&handle).await {
                p.write_data_point_to(&mut buf).unwrap();
            }
            stdout.write_all(&buf).await.unwrap();
        }
    }
}

#[derive(Debug)]
struct Interface {
    wdev: u64,
    ifindex: Option<u32>,
    iftype: Nl80211InterfaceType,
    tags: HashMap<String, String>,
    fields: HashMap<String, FieldValue>,
}

impl Interface {
    fn datapoint_builder(&self, measurement: impl Into<String>) -> DataPointBuilder {
        let mut builder = DataPoint::builder(measurement);
        for (k, v) in &self.tags {
            builder = builder.tag(k, v)
        }
        builder
    }
    fn interface_datapoint(&self) -> Result<DataPoint, DataPointError> {
        let mut builder = self.datapoint_builder("nl80211".to_owned());
        for (k, v) in &self.fields {
            builder = builder.field(k, v.clone());
        }
        builder.build()
    }

    async fn station_dump(&self, handle: &Nl80211Handle) -> Vec<DataPoint> {
        if self.iftype == Nl80211InterfaceType::Station && let Some(ifindex) = self.ifindex {
            let mut sta_handle = handle.station().dump(ifindex).execute().await;

            let mut out = Vec::new();
            while let Some(msg) = sta_handle.try_next().await.unwrap() {
                if msg.payload.cmd != Nl80211Command::NewStation {
                    continue
                }
                let mut builder = self.datapoint_builder("nl80211_station");
                let process_bitrate = |builder: DataPointBuilder, prefix: &str, rate_info: Vec<Nl80211RateInfo>| {
                    let mut builder = builder;
                    for a in rate_info {
                        use Nl80211RateInfo::*;
                        match a {
                            Bitrate32(v) => { builder = builder.field(format!("{prefix}-bitrate"), v as i64); }
                            Bitrate(v) => { builder = builder.field(format!("{prefix}-bitrate"), v as i64); }
                            MhzWidth(v) => { builder = builder.field(format!("{prefix}-width"), v as i64 * 1000000); }
                            _ => { debug!("unhandled {prefix} bitrate {a:?}"); }
                        }
                    }
                    builder
                };
                for a in msg.payload.attributes {
                    use Nl80211Attr::*;
                    match a {
                        Mac(addr) => {
                            builder = builder.tag("mac-address".to_owned(), addr.iter().map(|b| format!("{:02x}", b)).collect::<Vec<_>>().join(":"));
                        },
                        StationInfo(station_attributes) => {
                            use wl_nl80211::Nl80211StationInfo::*;
                            for a in station_attributes {
                                match a {
                                    ConnectedTime(t) => { builder = builder.field("connected-time-s", t as i64); }
                                    InactiveTime(t) => { builder = builder.field("inactive-time-ms", t as i64); }
                                    RxBytes(v) => { builder = builder.field("rx-bytes", v as i64); }
                                    TxBytes(v) => { builder = builder.field("tx-bytes", v as i64); }
                                    RxBytes64(v) => { builder = builder.field("rx-bytes", v as i64); }
                                    TxBytes64(v) => { builder = builder.field("tx-bytes", v as i64); }
                                    RxDuration(v) => { builder = builder.field("rx-duration-us", v as i64); }
                                    TxDuration(v) => { builder = builder.field("tx-duration-us", v as i64); }
                                    Signal(v) => { builder = builder.field("signal-strength-dbm", v as i64); }
                                    SignalAvg(v) => { builder = builder.field("average-signal-strength-dbm", v as i64); }
                                    RxPackets(v) => { builder = builder.field("rx-packets", v as i64); }
                                    TxPackets(v) => { builder = builder.field("tx-packets", v as i64); }
                                    TxRetries(v) => { builder = builder.field("tx-retries", v as i64); }
                                    TxFailed(v) => { builder = builder.field("tx-failed", v as i64); }
                                    ExpectedThroughput(v) => { builder = builder.field("expected-throughput", v as i64 * 1000); }
                                    AckSignal(v) => { builder = builder.field("ack-signal-strength-dbm", v as i64); }
                                    AckSignalAvg(v) => { builder = builder.field("average-ack-signal-strength-dbm", v as i64); }
                                    RxDropMisc(v) => { builder = builder.field("rx-drop-misc", v as i64); }
                                    BeaconLoss(v) => { builder = builder.field("beacon-loss", v as i64); }
                                    TxBitrate(v) => builder = process_bitrate(builder, "tx", v),
                                    RxBitrate(v) => builder = process_bitrate(builder, "rx", v),
                                    StationFlags(flags) => {
                                        for (name, value) in flags.mask.iter_names() {
                                            builder = builder.field(
                                                // convert name from camel case to kebab case
                                                name
                                                .match_indices(char::is_uppercase)
                                                .map(|(i, _)| i)
                                                .chain([name.len()])
                                                .tuple_windows()
                                                .map(|(i, j)| &name[i..j])
                                                .join("-")
                                                .to_lowercase(),
                                                flags.set.contains(value));
                                        }
                                    }
                                    _ => {debug!("unhandled station attribute {a:?}");}
                                }
                            }
                        }
                        _ => {}
                    }
                }
                if let Ok(p) = builder.build() {
                    out.push(p)
                }
            }
            out
        } else {
            Vec::new()
        }
    }
}

async fn get_interfaces(handle: &Nl80211Handle) -> Result<Vec<Interface>, Nl80211Error> {
    let mut interface_handle =
        handle.interface().get(Vec::new()).execute().await;

    let mut interfaces = Vec::new();
    while let Some(msg) = interface_handle.try_next().await? {
        let mut wdev = None;
        let mut ifindex = None;
        let mut iftype = None;
        let mut tags: HashMap<String, String> = HashMap::new();
        let mut fields: HashMap<String, FieldValue> = HashMap::new();
        let mut freq = None;
        let mut freq_offset = None;
        let mut channel_width = None;
        let mut center_freq1 = None;
        let mut center_freq2 = None;
        for a in msg.payload.attributes {
            use Nl80211Attr::*;
            match a {
                Wdev(d) => {
                    wdev = Some(d);
                    tags.insert("wdev".to_owned(), format!("{d}"));
                },
                IfIndex(i) => {
                    ifindex = Some(i);
                    tags.insert("if-index".to_owned(), format!("{i}"));
                },
                IfName(n) => { tags.insert("if-name".to_owned(), n); }
                IfType(t) => {
                    iftype = Some(t);
                    tags.insert("type".to_owned(), format!("{:?}", t));
                },
                Mac(addr) => {
                    tags.insert("mac-address".to_owned(), addr.iter().map(|b| format!("{:02x}", b)).collect::<Vec<_>>().join(":"));
                },
                WiphyTxPowerLevel(l) => { fields.insert("wiphy-tx-power-level".to_owned(), (l as f64 / 100.0).into()); },
                WiphyFreq(f) => freq = Some(f),
                WiphyFreqOffset(f) => freq_offset = Some(f),
                ChannelWidth(w) => {
                    use wl_nl80211::Nl80211ChannelWidth::*;
                    channel_width = Some(w);
                    if let Some(width) = match w {
                        NoHt20 => Some(20),
                        Mhz80Plus80 => Some(160),
                        Mhz(m) => Some(m),
                        Other(_) => None,
                    } {
                        fields.insert("channel-width".to_owned(), (width as i64 * 1000000).into());
                    }
                }
                CenterFreq1(f) => {
                    center_freq1 = Some(f);
                }
                CenterFreq2(f) => {
                    center_freq2 = Some(f);
                }
                Ssid(s) => {
                    fields.insert("ssid".to_owned(), s.into());
                }
                _ => {}
            }
        }
        {
            use wl_nl80211::Nl80211ChannelWidth::*;
            let freq_hz = freq.map(|f| (f as i64) * 1000000 + freq_offset.unwrap_or(0) as i64 * 1000);
            if let Some(freq_hz) = freq_hz {
                fields.insert("wiphy-freq".to_owned(), freq_hz.into());
            }
            let center_freq_hz = match (channel_width, center_freq1, freq_hz) {
                (Some(Mhz80Plus80), _, _) => None,
                (Some(Mhz(_)|NoHt20), Some(f), _) => Some((f as i64) * 1000000),
                (Some(Mhz(_)|NoHt20), _, freq_hz) => freq_hz,
                (_, _, _) => None,
            };
            if let Some(center_freq_hz) = center_freq_hz {
                fields.insert("center-frequency".to_owned(), center_freq_hz.into());
            }
            if let Some((lower_freq_hz, upper_freq_hz)) = match (channel_width, center_freq1, center_freq2) {
                (Some(Mhz80Plus80), Some(center_freq1), Some(center_freq2)) =>
                    Some((
                        (std::cmp::min(center_freq1, center_freq2) - 40) as i64 * 1000000,
                        (std::cmp::max(center_freq1, center_freq2) + 40) as i64 * 1000000
                    )),
                (Some(NoHt20), _, _) => center_freq_hz.map(|f| (f-10000000, f+10000000)),
                (Some(Mhz(m)), _, _) => {
                    let hz = m as i64 * 1000000;
                    center_freq_hz.map(|f| (f-(hz/2), f+(hz/2)))
                }
                (_, _, _) => None,
            } {
                fields.insert("lower-frequency".to_owned(), lower_freq_hz.into());
                fields.insert("upper-frequency".to_owned(), upper_freq_hz.into());
            }
        }
        if let Some(wdev) = wdev && let Some(iftype) = iftype {
            interfaces.push(Interface{
                wdev, ifindex, iftype, tags, fields,
            });
        }
    }
    Ok(interfaces)
}
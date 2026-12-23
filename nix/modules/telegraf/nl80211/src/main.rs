// SPDX-License-Identifier: MIT

use std::{collections::HashMap, sync::mpsc::channel};

use futures_util::stream::TryStreamExt;
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use wl_nl80211::{Nl80211Attr, Nl80211Error, Nl80211Handle, Nl80211InterfaceType, Nl80211Message};
use influxdb2::models::{DataPoint, FieldValue, WriteDataPoint, data_point::{DataPointBuilder, DataPointError}};

fn main() {
    let rt = tokio::runtime::Builder::new_current_thread()
        .enable_io()
        .build()
        .unwrap();
    rt.block_on(run_loop()).expect("loop failed");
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
            println!("{interface:?}");
            if let Ok(p) = interface.interface_datapoint("nl80211") {
                let mut buf = Vec::new();
                p.write_data_point_to(&mut buf).unwrap();
                stdout.write_all(&buf).await.unwrap();
            }
            //let mut builder = interface.datapoint_builder("nl80211");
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
    fn interface_datapoint(&self, measurement: impl Into<String>) -> Result<DataPoint, DataPointError> {
        let mut builder = self.datapoint_builder(measurement);
        for (k, v) in &self.fields {
            builder = builder.field(k, v.clone());
        }
        builder.build()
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
            match a {
                Nl80211Attr::Wdev(d) => {
                    wdev = Some(d);
                    tags.insert("wdev".to_owned(), format!("{d}"));
                },
                Nl80211Attr::IfIndex(i) => {
                    ifindex = Some(i);
                    tags.insert("if-index".to_owned(), format!("{i}"));
                },
                Nl80211Attr::IfName(n) => { tags.insert("if-name".to_owned(), n); }
                Nl80211Attr::IfType(t) => {
                    iftype = Some(t);
                    tags.insert("type".to_owned(), format!("{:?}", t));
                },
                Nl80211Attr::Mac(addr) => {
                    tags.insert("mac-address".to_owned(), addr.iter().map(|b| format!("{:02x}", b)).collect::<Vec<_>>().join(":"));
                },
                Nl80211Attr::WiphyTxPowerLevel(l) => { fields.insert("wiphy-tx-power-level".to_owned(), (l as f64 / 100.0).into()); },
                Nl80211Attr::WiphyFreq(f) => freq = Some(f),
                Nl80211Attr::WiphyFreqOffset(f) => freq_offset = Some(f),
                Nl80211Attr::ChannelWidth(w) => {
                    channel_width = Some(w);
                    if let Some(width) = match w {
                        wl_nl80211::Nl80211ChannelWidth::NoHt20 => Some(20),
                        wl_nl80211::Nl80211ChannelWidth::Mhz80Plus80 => Some(160),
                        wl_nl80211::Nl80211ChannelWidth::Mhz(m) => Some(m),
                        wl_nl80211::Nl80211ChannelWidth::Other(_) => None,
                    } {
                        fields.insert("channel-width".to_owned(), (width as i64 * 1000000).into());
                    }
                }
                Nl80211Attr::CenterFreq1(f) => {
                    center_freq1 = Some(f);
                }
                Nl80211Attr::CenterFreq2(f) => {
                    center_freq2 = Some(f);
                }
                _ => {}
            }
        }
        if let Some(freq) = freq {
            fields.insert("wiphy-freq".to_owned(), (freq as i64 * 1000000 + freq_offset.unwrap_or(0) as i64 * 1000).into());
        }
        if let Some(wdev) = wdev && let Some(iftype) = iftype {
            interfaces.push(Interface{
                wdev, ifindex, iftype, tags, fields,
            });
        }
    }
    Ok(interfaces)
}
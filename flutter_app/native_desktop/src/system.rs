//! QUÉ HACE: Controles multimedia/volumen Win32, batería, red y métricas de hardware.
//! CÓMO FUNCIONA: Invoca `user32`, `kernel32`, `wininet` y `sysinfo` sin estado global mutable.
//! POR QUÉ: Provee telemetría real y acciones del sistema a escritorio Windows.

use serde_json::{json, Value};
use sysinfo::System;

#[repr(C)]
struct SystemPowerStatus {
    ac_line_status: u8,
    battery_flag: u8,
    battery_life_percent: u8,
    system_status_flag: u8,
    battery_life_time: u32,
    battery_full_life_time: u32,
}

#[link(name = "kernel32")]
extern "system" {
    fn GetSystemPowerStatus(lpSystemPowerStatus: *mut SystemPowerStatus) -> i32;
}

#[link(name = "wininet")]
extern "system" {
    fn InternetGetConnectedState(lpdwFlags: *mut u32, dwReserved: u32) -> i32;
}

#[link(name = "user32")]
extern "system" {
    fn keybd_event(bVk: u8, bScan: u8, dwFlags: u32, dwExtraInfo: usize);
}

const KEYEVENTF_KEYUP: u32 = 0x0002;

fn tap_vk(vk: u8) {
    unsafe {
        keybd_event(vk, 0, 0, 0);
        keybd_event(vk, 0, KEYEVENTF_KEYUP, 0);
    }
}

pub fn media_control(action: &str) -> bool {
    let vk = match action.to_lowercase().as_str() {
        "play" | "pause" | "playpause" | "toggle" => 0xB3,
        "next" => 0xB0,
        "previous" | "prev" => 0xB1,
        "stop" => 0xB2,
        _ => return false,
    };
    tap_vk(vk);
    true
}

pub fn volume_control(action: &str) -> bool {
    let vk = match action.to_lowercase().as_str() {
        "up" | "raise" | "increase" => 0xAF,
        "down" | "lower" | "decrease" => 0xAE,
        "mute" | "togglemute" => 0xAD,
        _ => return false,
    };
    tap_vk(vk);
    true
}

pub fn battery_status() -> Value {
    let mut s = SystemPowerStatus {
        ac_line_status: 255,
        battery_flag: 0,
        battery_life_percent: 255,
        system_status_flag: 0,
        battery_life_time: 0,
        battery_full_life_time: 0,
    };
    if unsafe { GetSystemPowerStatus(&mut s) } == 0 {
        return json!({ "level": -1, "isCharging": false, "hasBattery": false });
    }
    let has_battery = (s.battery_flag & 128) == 0;
    let level = if s.battery_life_percent <= 100 { s.battery_life_percent as i32 } else { 100 };
    let is_charging = (s.battery_flag & 8) != 0 || s.ac_line_status == 1;
    json!({
        "level": level,
        "isCharging": is_charging,
        "plugged": s.ac_line_status == 1,
        "hasBattery": has_battery,
    })
}

pub fn network_transport() -> String {
    let mut flags: u32 = 0;
    let connected = unsafe { InternetGetConnectedState(&mut flags, 0) } != 0;
    if !connected {
        "none".into()
    } else if (flags & 0x02) != 0 {
        "wifi".into()
    } else {
        "wifi".into()
    }
}

pub fn metrics_json() -> Value {
    let mut sys = System::new();
    sys.refresh_memory();
    sys.refresh_cpu_usage();
    json!({
        "ramTotalMb": sys.total_memory() / (1024 * 1024),
        "ramAvailableMb": sys.available_memory() / (1024 * 1024),
        "cpuCount": sys.cpus().len(),
    })
}

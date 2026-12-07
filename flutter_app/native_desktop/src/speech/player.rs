//! QUÉ HACE: Reproductor nativo de notas de voz Win32 MCI y lector real de duración WAV/audio.
//! CÓMO FUNCIONA: Ejecuta `mciSendStringW` en hilo dedicado para evitar afinidad de hilo rota.
//! POR QUÉ: Habilita play, pause, seek, speed, estado y duración real en NanoAI Desktop.

use std::sync::mpsc::{self, Sender};
use std::sync::OnceLock;
use std::thread;

use serde_json::{json, Value};

use super::wav_recorder;

#[link(name = "winmm")]
extern "system" {
    fn mciSendStringW(lpszCommand: *const u16, lpszReturnString: *mut u16, cchReturn: u32, hwndCallback: usize) -> u32;
}

const ALIAS: &str = "nano_voice_mci";

enum MciCmd {
    Play { path: String, owner_id: String, pos_ms: Option<i64>, reply: Sender<bool> },
    Pause(Sender<bool>),
    Stop { owner_id: String, reply: Sender<bool> },
    Seek { pos_ms: i64, reply: Sender<bool> },
    SetSpeed { speed: f64, reply: Sender<bool> },
    Status(Sender<Value>),
    Duration { path: String, reply: Sender<i64> },
}

#[derive(Default)]
struct PlayerState {
    owner_id: String,
    path: String,
    speed: f64,
    opened: bool,
}

static TX: OnceLock<Sender<MciCmd>> = OnceLock::new();

fn mci_call(cmd: &str) -> Result<String, u32> {
    let wcmd: Vec<u16> = cmd.encode_utf16().chain(std::iter::once(0)).collect();
    let mut ret = [0u16; 256];
    let err = unsafe { mciSendStringW(wcmd.as_ptr(), ret.as_mut_ptr(), ret.len() as u32, 0) };
    if err != 0 {
        return Err(err);
    }
    let end = ret.iter().position(|&c| c == 0).unwrap_or(ret.len());
    Ok(String::from_utf16_lossy(&ret[..end]).trim().to_string())
}

fn spawn_worker() -> Sender<MciCmd> {
    let (tx, rx) = mpsc::channel::<MciCmd>();
    let _ = thread::Builder::new().name("nano_mci_audio".into()).spawn(move || {
        let mut st = PlayerState { speed: 1.0, ..Default::default() };
        while let Ok(cmd) = rx.recv() {
            match cmd {
                MciCmd::Play { path, owner_id, pos_ms, reply } => {
                    let ok = handle_play(&mut st, &path, &owner_id, pos_ms);
                    let _ = reply.send(ok);
                }
                MciCmd::Pause(reply) => {
                    let ok = st.opened && mci_call(&format!("pause {ALIAS}")).is_ok();
                    let _ = reply.send(ok);
                }
                MciCmd::Stop { owner_id, reply } => {
                    if !owner_id.is_empty() && st.owner_id != owner_id {
                        let _ = reply.send(false);
                        continue;
                    }
                    let _ = mci_call(&format!("close {ALIAS}"));
                    st.opened = false;
                    st.owner_id.clear();
                    st.path.clear();
                    let _ = reply.send(true);
                }
                MciCmd::Seek { pos_ms, reply } => {
                    let ok = st.opened && mci_call(&format!("seek {ALIAS} to {}", pos_ms.max(0))).is_ok()
                        && mci_call(&format!("play {ALIAS}")).is_ok();
                    let _ = reply.send(ok);
                }
                MciCmd::SetSpeed { speed, reply } => {
                    let clamped = speed.clamp(0.5, 2.0);
                    st.speed = clamped;
                    let mci_spd = (clamped * 1000.0).round() as i64;
                    let _ = if st.opened { mci_call(&format!("set {ALIAS} speed {mci_spd}")).is_ok() } else { true };
                    let _ = reply.send(true);
                }
                MciCmd::Status(reply) => {
                    let _ = reply.send(query_status(&st));
                }
                MciCmd::Duration { path, reply } => {
                    let _ = reply.send(measure_duration(&path));
                }
            }
        }
    });
    tx
}

fn handle_play(st: &mut PlayerState, path: &str, owner_id: &str, pos_ms: Option<i64>) -> bool {
    if path.trim().is_empty() {
        return false;
    }
    if st.path != path || !st.opened {
        let _ = mci_call(&format!("close {ALIAS}"));
        let safe = path.replace('"', "");
        if mci_call(&format!("open \"{safe}\" alias {ALIAS}")).is_err() {
            st.opened = false;
            return false;
        }
        let _ = mci_call(&format!("set {ALIAS} time format milliseconds"));
        st.opened = true;
        st.path = path.to_string();
    }
    st.owner_id = owner_id.to_string();
    let play_cmd = match pos_ms {
        Some(ms) if ms > 0 => format!("play {ALIAS} from {ms}"),
        _ => format!("play {ALIAS}"),
    };
    mci_call(&play_cmd).is_ok()
}

fn query_status(st: &PlayerState) -> Value {
    if !st.opened {
        return json!({ "state": "idle", "positionMs": 0, "durationMs": 0, "speed": st.speed });
    }
    let mode = mci_call(&format!("status {ALIAS} mode")).unwrap_or_else(|_| "stopped".into());
    let pos = mci_call(&format!("status {ALIAS} position")).ok().and_then(|s| s.parse::<i64>().ok()).unwrap_or(0);
    let dur = mci_call(&format!("status {ALIAS} length")).ok().and_then(|s| s.parse::<i64>().ok()).unwrap_or(0);
    json!({
        "playing": mode == "playing",
        "state": mode,
        "ownerId": st.owner_id,
        "path": st.path,
        "positionMs": pos,
        "durationMs": dur,
        "speed": st.speed,
    })
}

fn measure_duration(path: &str) -> i64 {
    if let Some(wav_ms) = wav_recorder::wav_duration_ms(path) {
        return wav_ms;
    }
    let alias = "nano_dur_probe";
    let safe = path.replace('"', "");
    if mci_call(&format!("open \"{safe}\" alias {alias}")).is_err() {
        return 0;
    }
    let _ = mci_call(&format!("set {alias} time format milliseconds"));
    let dur = mci_call(&format!("status {alias} length")).ok().and_then(|s| s.parse::<i64>().ok()).unwrap_or(0);
    let _ = mci_call(&format!("close {alias}"));
    dur
}

fn sender() -> &'static Sender<MciCmd> {
    TX.get_or_init(spawn_worker)
}

/// Envía un comando booleano síncrono al hilo propietario MCI.
fn send_bool(build: impl FnOnce(Sender<bool>) -> MciCmd) -> bool {
    let (reply, rx) = mpsc::channel();
    sender().send(build(reply)).is_ok() && rx.recv().unwrap_or(false)
}

pub fn play(path: &str, owner_id: &str, pos_ms: Option<i64>) -> bool {
    send_bool(|reply| MciCmd::Play { path: path.into(), owner_id: owner_id.into(), pos_ms, reply })
}

pub fn pause() -> bool { send_bool(MciCmd::Pause) }
pub fn stop(owner_id: &str) -> bool { send_bool(|reply| MciCmd::Stop { owner_id: owner_id.into(), reply }) }
pub fn seek(pos_ms: i64) -> bool { send_bool(|reply| MciCmd::Seek { pos_ms, reply }) }
pub fn set_speed(speed: f64) -> bool { send_bool(|reply| MciCmd::SetSpeed { speed, reply }) }

pub fn status() -> Value {
    let (reply, rx) = mpsc::channel();
    let idle = || json!({ "state": "idle", "positionMs": 0, "durationMs": 0, "speed": 1.0 });
    if sender().send(MciCmd::Status(reply)).is_err() {
        return idle();
    }
    rx.recv().unwrap_or_else(|_| idle())
}

pub fn duration_ms(path: &str) -> i64 {
    let (reply, rx) = mpsc::channel();
    if sender().send(MciCmd::Duration { path: path.into(), reply }).is_err() {
        return 0;
    }
    rx.recv().unwrap_or(0)
}

pub fn convert_to_wav(input_path: &str, output_path: &str) -> Value {
    wav_recorder::convert_wav(input_path, output_path)
}

//! QUÉ HACE: Síntesis de voz nativa Windows mediante COM SAPI 5 (`ISpVoice`).
//! CÓMO FUNCIONA: Hilo STA dedicado con vtable COM pura (ole32) para Speak/Stop/GetStatus.
//! POR QUÉ: Evita canales ausentes de Android y mantiene SAPI estable entre hilos Flutter.

use std::ffi::c_void;
use std::sync::mpsc::{self, Sender};
use std::sync::OnceLock;
use std::thread;

#[repr(C)]
#[derive(Copy, Clone)]
struct Guid {
    data1: u32,
    data2: u16,
    data3: u16,
    data4: [u8; 8],
}

#[repr(C)]
struct SpVoiceStatus {
    dw_current_stream: u32,
    dw_last_stream_queued: u32,
    hr_last_result: i32,
    dw_running_state: u32,
    ul_input_word_pos: u32,
    ul_input_word_len: u32,
    ul_input_sentence_pos: u32,
    ul_input_sentence_len: u32,
    l_bookmark_id: i32,
    phoneme_id: u16,
    _pad: u16,
    viseme_id: u32,
    dw_reserved1: u32,
    dw_reserved2: u32,
}

#[repr(C)]
struct ISpVoice {
    vtable: *const [*const c_void; 35],
}

#[link(name = "ole32")]
extern "system" {
    fn CoInitializeEx(pvReserved: *mut c_void, dwCoInit: u32) -> i32;
    fn CoUninitialize();
    fn CLSIDFromProgID(lpszProgID: *const u16, lpclsid: *mut Guid) -> i32;
    fn IIDFromString(lpsz: *const u16, lpiid: *mut Guid) -> i32;
    fn CoCreateInstance(
        rclsid: *const Guid,
        pUnkOuter: *mut c_void,
        dwClsContext: u32,
        riid: *const Guid,
        ppv: *mut *mut c_void,
    ) -> i32;
}

const COINIT_APARTMENTTHREADED: u32 = 0x2;
const CLSCTX_ALL: u32 = 0x17;
const SPF_ASYNC: u32 = 1;
const SPF_PURGEBEFORESPEAK: u32 = 2;
const SPRS_IS_SPEAKING: u32 = 2;

enum TtsCmd {
    Speak { text: String, rate: f64, wait_done: bool, reply: Sender<bool> },
    Stop(Sender<bool>),
    IsSpeaking(Sender<bool>),
    Shutdown,
}

static TX: OnceLock<Sender<TtsCmd>> = OnceLock::new();

fn wide_z(s: &str) -> Vec<u16> {
    s.encode_utf16().chain(std::iter::once(0)).collect()
}

unsafe fn create_sp_voice() -> Option<*mut ISpVoice> {
    let mut clsid = Guid { data1: 0, data2: 0, data3: 0, data4: [0; 8] };
    let mut iid = clsid;
    let prog_id = wide_z("SAPI.SpVoice");
    let iid_str = wide_z("{6C44DF74-72B9-4992-A1EC-EF996E0422D4}");
    if CLSIDFromProgID(prog_id.as_ptr(), &mut clsid) < 0 {
        return None;
    }
    if IIDFromString(iid_str.as_ptr(), &mut iid) < 0 {
        return None;
    }
    let mut raw: *mut c_void = std::ptr::null_mut();
    if CoCreateInstance(&clsid, std::ptr::null_mut(), CLSCTX_ALL, &iid, &mut raw) < 0 || raw.is_null() {
        return None;
    }
    Some(raw.cast())
}

unsafe fn vtable_fn<F: Copy>(voice: *mut ISpVoice, idx: usize) -> F {
    std::mem::transmute_copy(&(*(*voice).vtable)[idx])
}

fn spawn_worker() -> Sender<TtsCmd> {
    let (tx, rx) = mpsc::channel::<TtsCmd>();
    let _ = thread::Builder::new().name("nano_sapi_tts".into()).spawn(move || unsafe {
        let co_hr = CoInitializeEx(std::ptr::null_mut(), COINIT_APARTMENTTHREADED);
        let voice = create_sp_voice();
        while let Ok(cmd) = rx.recv() {
            match cmd {
                TtsCmd::Speak { text, rate, wait_done, reply } => {
                    let Some(v) = voice else {
                        let _ = reply.send(false);
                        continue;
                    };
                    // Vtable ISpVoice: IUnknown(0-2) + ISpNotifySource(3-9) + ISpEventSource(10-12).
                    // Propios: Speak=20, GetStatus=22, SetRate=26, WaitUntilDone=30 (auditoría V01).
                    let set_rate: extern "system" fn(*mut ISpVoice, i32) -> i32 = vtable_fn(v, 26);
                    let sapi_rate = ((rate - 1.0) * 6.0).round().clamp(-10.0, 10.0) as i32;
                    set_rate(v, sapi_rate);
                    let speak_fn: extern "system" fn(*mut ISpVoice, *const u16, u32, *mut u32) -> i32 = vtable_fn(v, 20);
                    let wtext = wide_z(&text);
                    let hr = speak_fn(v, wtext.as_ptr(), SPF_ASYNC | SPF_PURGEBEFORESPEAK, std::ptr::null_mut());
                    if hr >= 0 && wait_done {
                        let wait_fn: extern "system" fn(*mut ISpVoice, u32) -> i32 = vtable_fn(v, 30);
                        wait_fn(v, 120_000);
                    }
                    let _ = reply.send(hr >= 0);
                }
                TtsCmd::Stop(reply) => {
                    if let Some(v) = voice {
                        let speak_fn: extern "system" fn(*mut ISpVoice, *const u16, u32, *mut u32) -> i32 = vtable_fn(v, 20);
                        let empty = wide_z("");
                        let hr = speak_fn(v, empty.as_ptr(), SPF_ASYNC | SPF_PURGEBEFORESPEAK, std::ptr::null_mut());
                        let _ = reply.send(hr >= 0);
                    } else {
                        let _ = reply.send(false);
                    }
                }
                TtsCmd::IsSpeaking(reply) => {
                    let mut active = false;
                    if let Some(v) = voice {
                        let status_fn: extern "system" fn(*mut ISpVoice, *mut SpVoiceStatus, *mut *mut u16) -> i32 = vtable_fn(v, 22);
                        let mut st: SpVoiceStatus = std::mem::zeroed();
                        if status_fn(v, &mut st, std::ptr::null_mut()) >= 0 {
                            active = (st.dw_running_state & SPRS_IS_SPEAKING) != 0;
                        }
                    }
                    let _ = reply.send(active);
                }
                TtsCmd::Shutdown => break,
            }
        }
        if let Some(v) = voice {
            let release: extern "system" fn(*mut ISpVoice) -> u32 = vtable_fn(v, 2);
            release(v);
        }
        if co_hr >= 0 {
            CoUninitialize();
        }
    });
    tx
}

fn sender() -> &'static Sender<TtsCmd> {
    TX.get_or_init(spawn_worker)
}

pub fn speak(text: &str, rate: f64, wait_done: bool) -> bool {
    if text.trim().is_empty() {
        return false;
    }
    let (reply, rx) = mpsc::channel();
    if sender().send(TtsCmd::Speak { text: text.to_string(), rate, wait_done, reply }).is_err() {
        return false;
    }
    rx.recv().unwrap_or(false)
}

pub fn stop() -> bool {
    let (reply, rx) = mpsc::channel();
    sender().send(TtsCmd::Stop(reply)).is_ok() && rx.recv().unwrap_or(false)
}

pub fn is_speaking() -> bool {
    let (reply, rx) = mpsc::channel();
    sender().send(TtsCmd::IsSpeaking(reply)).is_ok() && rx.recv().unwrap_or(false)
}

pub fn shutdown() {
    if let Some(tx) = TX.get() {
        let _ = tx.send(TtsCmd::Shutdown);
    }
}

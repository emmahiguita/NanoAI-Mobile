//! QUÉ HACE: Captura real de micrófono Win32 (`waveIn` 16 kHz PCM mono) + detector VAD RMS.
//! CÓMO FUNCIONA: Doble buffer sincronizado con `CreateEventW`; delega WAV a `wav_recorder`.
//! POR QUÉ: Alimenta STT local e indicador RMS respetando el límite < 200 líneas.

use std::ffi::c_void;
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::{Mutex, OnceLock};
use std::thread;
use std::time::{Duration, Instant};

use serde_json::Value;

use super::wav_recorder;
use super::wavein_ffi::{
    waveInAddBuffer, waveInClose, waveInOpen, waveInPrepareHeader, waveInReset, waveInStart,
    waveInStop, waveInUnprepareHeader, CloseHandle, CreateEventW, WaitForSingleObject,
    WaveFormatEx, WaveHdr, CALLBACK_EVENT, WAVE_MAPPER, WHDR_DONE,
};

const CHUNK_BYTES: usize = 3200;
// V20: pre-roll de 600ms @ 16kHz/16-bit retenido al iniciar una captura (onset de frase).
const PRE_ROLL_BYTES: usize = 19_200;

static RMS_BITS: AtomicU32 = AtomicU32::new(0);
static ACTIVE: AtomicBool = AtomicBool::new(false);
static PCM_BUF: OnceLock<Mutex<Vec<u8>>> = OnceLock::new();
static WAVE_THREAD: OnceLock<Mutex<Option<thread::JoinHandle<()>>>> = OnceLock::new();

fn wave_thread_slot() -> &'static Mutex<Option<thread::JoinHandle<()>>> {
    WAVE_THREAD.get_or_init(|| Mutex::new(None))
}

pub fn current_rms() -> f32 {
    f32::from_bits(RMS_BITS.load(Ordering::Relaxed))
}

fn pcm_store() -> &'static Mutex<Vec<u8>> {
    PCM_BUF.get_or_init(|| Mutex::new(Vec::new()))
}

fn compute_rms(pcm: &[u8]) -> f32 {
    if pcm.len() < 2 {
        return 0.0;
    }
    let samples = pcm.chunks_exact(2).len() as f64;
    let sum_sq: f64 = pcm.chunks_exact(2).map(|c| {
        let s = i16::from_le_bytes([c[0], c[1]]) as f64 / 32768.0;
        s * s
    }).sum();
    ((sum_sq / samples.max(1.0)).sqrt() as f32 * 4.0).clamp(0.0, 1.0)
}

fn ensure_capture_running() -> bool {
    if ACTIVE.swap(true, Ordering::SeqCst) {
        return true;
    }
    let spawned = thread::Builder::new().name("nano_wavein".into()).spawn(|| unsafe {
        let event = CreateEventW(std::ptr::null_mut(), 0, 0, std::ptr::null());
        if event.is_null() {
            ACTIVE.store(false, Ordering::SeqCst);
            return;
        }
        let fmt = WaveFormatEx {
            w_format_tag: 1, n_channels: 1, n_samples_per_sec: 16_000,
            n_avg_bytes_per_sec: 32_000, n_block_align: 2, w_bits_per_sample: 16, cb_size: 0,
        };
        let mut hwi: *mut c_void = std::ptr::null_mut();
        if waveInOpen(&mut hwi, WAVE_MAPPER, &fmt, event as usize, 0, CALLBACK_EVENT) != 0 || hwi.is_null() {
            CloseHandle(event);
            ACTIVE.store(false, Ordering::SeqCst);
            return;
        }
        let mut bufs = [vec![0u8; CHUNK_BYTES], vec![0u8; CHUNK_BYTES]];
        let mut hdrs: [WaveHdr; 2] = std::mem::zeroed();
        for i in 0..2 {
            hdrs[i].lp_data = bufs[i].as_mut_ptr();
            hdrs[i].dw_buffer_length = CHUNK_BYTES as u32;
            waveInPrepareHeader(hwi, &mut hdrs[i], std::mem::size_of::<WaveHdr>() as u32);
            waveInAddBuffer(hwi, &mut hdrs[i], std::mem::size_of::<WaveHdr>() as u32);
        }
        waveInStart(hwi);
        loop {
            WaitForSingleObject(event, 120);
            let active = ACTIVE.load(Ordering::Relaxed);
            for hdr in &mut hdrs {
                if (hdr.dw_flags & WHDR_DONE) != 0 {
                    let recorded = (hdr.dw_bytes_recorded as usize).min(CHUNK_BYTES);
                    if recorded > 0 {
                        let slice = std::slice::from_raw_parts(hdr.lp_data, recorded);
                        RMS_BITS.store(compute_rms(slice).to_bits(), Ordering::Relaxed);
                        if let Ok(mut guard) = pcm_store().lock() {
                            guard.extend_from_slice(slice);
                            if guard.len() > 1_920_000 {
                                let drop_n = guard.len() - 1_920_000;
                                guard.drain(..drop_n);
                            }
                        }
                        wav_recorder::write_recorded_chunk(slice);
                    }
                    hdr.dw_bytes_recorded = 0;
                    if active {
                        waveInAddBuffer(hwi, hdr, std::mem::size_of::<WaveHdr>() as u32);
                    }
                }
            }
            // V21: drenar el último buffer completado aunque ACTIVE ya sea false.
            if !active {
                break;
            }
        }
        waveInStop(hwi);
        waveInReset(hwi);
        for hdr in &mut hdrs {
            waveInUnprepareHeader(hwi, hdr, std::mem::size_of::<WaveHdr>() as u32);
        }
        waveInClose(hwi);
        CloseHandle(event);
        RMS_BITS.store(0, Ordering::Relaxed);
    });
    match spawned {
        Ok(handle) => {
            if let Ok(mut slot) = wave_thread_slot().lock() {
                *slot = Some(handle);
            }
            true
        }
        Err(_) => {
            ACTIVE.store(false, Ordering::SeqCst);
            false
        }
    }
}

pub fn start_listening() -> bool {
    if let Ok(mut g) = pcm_store().lock() {
        // V20: retener 600ms de pre-roll en vez de limpiar (el onset de la frase no se pierde).
        if g.len() > PRE_ROLL_BYTES {
            let drop_n = g.len() - PRE_ROLL_BYTES;
            g.drain(..drop_n);
        }
    }
    ensure_capture_running()
}

pub fn stop_listening() -> bool {
    if !wav_recorder::has_active_recorder() {
        ACTIVE.store(false, Ordering::SeqCst);
    }
    true
}

pub fn cancel() {
    ACTIVE.store(false, Ordering::SeqCst);
    if let Ok(mut g) = pcm_store().lock() {
        g.clear();
    }
    let _ = wav_recorder::cancel_recording_file();
}

pub fn consume_pcm_b64() -> String {
    let bytes = pcm_store().lock().ok().map(|mut g| std::mem::take(&mut *g)).unwrap_or_default();
    wav_recorder::b64_encode(&bytes)
}

pub fn capture_utterance_b64(silence_ms: u64, max_ms: u64) -> String {
    if !start_listening() {
        return String::new();
    }
    let start = Instant::now();
    let mut heard_voice = false;
    let mut last_voice = Instant::now();
    while ACTIVE.load(Ordering::Relaxed) && start.elapsed() < Duration::from_millis(max_ms) {
        thread::sleep(Duration::from_millis(80));
        if current_rms() > 0.045 {
            heard_voice = true;
            last_voice = Instant::now();
        } else if heard_voice && last_voice.elapsed() >= Duration::from_millis(silence_ms) {
            break;
        }
    }
    stop_listening();
    // V21: si no hay recorder WAV activo, unirse al hilo waveIn para garantizar que el
    // último buffer completado ya esté en PCM_BUF antes de consumir la cola.
    if !wav_recorder::has_active_recorder() {
        let handle = wave_thread_slot().lock().ok().and_then(|mut slot| slot.take());
        if let Some(handle) = handle {
            let _ = handle.join();
        }
    }
    consume_pcm_b64()
}

pub fn start_recording_wav(path_arg: &str) -> bool {
    wav_recorder::start_recording_file(path_arg).is_some() && ensure_capture_running()
}

pub fn stop_recording_wav() -> Value {
    ACTIVE.store(false, Ordering::SeqCst);
    wav_recorder::stop_recording_file()
}

pub fn cancel_recording_wav() -> bool {
    wav_recorder::cancel_recording_file()
}

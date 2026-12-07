//! QUÉ HACE: Grabación RIFF/WAV real, lectura de duración WAV y codificación Base64 PCM.
//! CÓMO FUNCIONA: Mantiene escritor bajo Mutex, actualiza tamaño RIFF al detener y mide duración.
//! POR QUÉ: Desacopla persistencia WAV del bucle Win32 `waveIn` para mantener archivos < 200 líneas.

use std::fs::{self, File};
use std::io::{Read, Seek, SeekFrom, Write};
use std::path::PathBuf;
use std::sync::{Mutex, OnceLock};

use serde_json::{json, Value};

pub struct WavRecorder {
    path: String,
    file: File,
    data_bytes: u32,
}

static REC_STATE: OnceLock<Mutex<Option<WavRecorder>>> = OnceLock::new();

fn rec_store() -> &'static Mutex<Option<WavRecorder>> {
    REC_STATE.get_or_init(|| Mutex::new(None))
}

pub fn has_active_recorder() -> bool {
    rec_store().lock().ok().map(|g| g.is_some()).unwrap_or(false)
}

pub fn write_recorded_chunk(slice: &[u8]) {
    if let Ok(mut rec) = rec_store().lock() {
        if let Some(r) = rec.as_mut() {
            if r.file.write_all(slice).is_ok() {
                r.data_bytes = r.data_bytes.saturating_add(slice.len() as u32);
            }
        }
    }
}

pub fn write_wav_header(file: &mut File, data_bytes: u32) -> std::io::Result<()> {
    let mut h = [0u8; 44];
    h[0..4].copy_from_slice(b"RIFF");
    h[4..8].copy_from_slice(&(36u32.saturating_add(data_bytes)).to_le_bytes());
    h[8..16].copy_from_slice(b"WAVEfmt ");
    h[16..20].copy_from_slice(&16u32.to_le_bytes());
    h[20..22].copy_from_slice(&1u16.to_le_bytes());
    h[22..24].copy_from_slice(&1u16.to_le_bytes());
    h[24..28].copy_from_slice(&16_000u32.to_le_bytes());
    h[28..32].copy_from_slice(&32_000u32.to_le_bytes());
    h[32..34].copy_from_slice(&2u16.to_le_bytes());
    h[34..36].copy_from_slice(&16u16.to_le_bytes());
    h[36..40].copy_from_slice(b"data");
    h[40..44].copy_from_slice(&data_bytes.to_le_bytes());
    file.seek(SeekFrom::Start(0))?;
    file.write_all(&h)
}

pub fn start_recording_file(path_arg: &str) -> Option<String> {
    let path = if path_arg.trim().is_empty() {
        std::env::temp_dir().join("nano_voice_note.wav").to_string_lossy().into_owned()
    } else {
        path_arg.to_string()
    };
    if let Some(parent) = PathBuf::from(&path).parent() {
        let _ = fs::create_dir_all(parent);
    }
    let mut file = File::create(&path).ok()?;
    write_wav_header(&mut file, 0).ok()?;
    if let Ok(mut g) = rec_store().lock() {
        *g = Some(WavRecorder { path: path.clone(), file, data_bytes: 0 });
    }
    Some(path)
}

pub fn stop_recording_file() -> Value {
    let rec = rec_store().lock().ok().and_then(|mut g| g.take());
    let Some(mut r) = rec else {
        return Value::Null;
    };
    let _ = write_wav_header(&mut r.file, r.data_bytes);
    let _ = r.file.flush();
    let duration_ms = ((r.data_bytes as u64) * 1000) / 32_000;
    json!({ "path": r.path, "durationMs": duration_ms, "bytes": r.data_bytes + 44 })
}

pub fn cancel_recording_file() -> bool {
    if let Some(r) = rec_store().lock().ok().and_then(|mut g| g.take()) {
        drop(r.file);
        let _ = fs::remove_file(r.path);
    }
    true
}

pub fn wav_duration_ms(path: &str) -> Option<i64> {
    let mut f = File::open(path).ok()?;
    let mut head = [0u8; 44];
    f.read_exact(&mut head).ok()?;
    if &head[0..4] != b"RIFF" || &head[8..12] != b"WAVE" {
        return None;
    }
    let byte_rate = u32::from_le_bytes([head[28], head[29], head[30], head[31]]);
    if byte_rate == 0 {
        return None;
    }
    let len = f.seek(SeekFrom::End(0)).ok()?;
    Some(((len.saturating_sub(44) * 1000) / byte_rate as u64) as i64)
}

pub fn convert_wav(input_path: &str, output_path: &str) -> Value {
    if input_path.to_lowercase().ends_with(".wav") && fs::copy(input_path, output_path).is_ok() {
        return Value::String(output_path.to_string());
    }
    Value::Null
}

pub fn b64_encode(input: &[u8]) -> String {
    const TBL: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(input.len().div_ceil(3) * 4);
    for chunk in input.chunks(3) {
        let b0 = chunk[0] as usize;
        let b1 = *chunk.get(1).unwrap_or(&0) as usize;
        let b2 = *chunk.get(2).unwrap_or(&0) as usize;
        let n = (b0 << 16) | (b1 << 8) | b2;
        out.push(TBL[(n >> 18) & 63] as char);
        out.push(TBL[(n >> 12) & 63] as char);
        out.push(if chunk.len() > 1 { TBL[(n >> 6) & 63] as char } else { '=' });
        out.push(if chunk.len() > 2 { TBL[n & 63] as char } else { '=' });
    }
    out
}

//! QUÉ HACE: Declaraciones FFI Win32 (`winmm waveIn` + `kernel32` eventos) para captura de audio.
//! CÓMO FUNCIONA: Define `WaveFormatEx`, `WaveHdr`, constantes y enlaces externos sin lógica de estado.
//! POR QUÉ: Desacopla el ABI Win32 del bucle de captura en `capture.rs` (< 195 líneas).

use std::ffi::c_void;

#[repr(C)]
pub struct WaveFormatEx {
    pub w_format_tag: u16,
    pub n_channels: u16,
    pub n_samples_per_sec: u32,
    pub n_avg_bytes_per_sec: u32,
    pub n_block_align: u16,
    pub w_bits_per_sample: u16,
    pub cb_size: u16,
}

#[repr(C)]
pub struct WaveHdr {
    pub lp_data: *mut u8,
    pub dw_buffer_length: u32,
    pub dw_bytes_recorded: u32,
    pub dw_user: usize,
    pub dw_flags: u32,
    pub dw_loops: u32,
    pub lp_next: *mut WaveHdr,
    pub reserved: usize,
}

#[link(name = "winmm")]
extern "system" {
    pub fn waveInOpen(phwi: *mut *mut c_void, dev: u32, pwfx: *const WaveFormatEx, cb: usize, inst: usize, fdw: u32) -> u32;
    pub fn waveInPrepareHeader(hwi: *mut c_void, pwh: *mut WaveHdr, cbwh: u32) -> u32;
    pub fn waveInAddBuffer(hwi: *mut c_void, pwh: *mut WaveHdr, cbwh: u32) -> u32;
    pub fn waveInStart(hwi: *mut c_void) -> u32;
    pub fn waveInStop(hwi: *mut c_void) -> u32;
    pub fn waveInReset(hwi: *mut c_void) -> u32;
    pub fn waveInUnprepareHeader(hwi: *mut c_void, pwh: *mut WaveHdr, cbwh: u32) -> u32;
    pub fn waveInClose(hwi: *mut c_void) -> u32;
}

#[link(name = "kernel32")]
extern "system" {
    pub fn CreateEventW(attrs: *mut c_void, manual: i32, init: i32, name: *const u16) -> *mut c_void;
    pub fn WaitForSingleObject(handle: *mut c_void, ms: u32) -> u32;
    pub fn CloseHandle(handle: *mut c_void) -> i32;
}

pub const WAVE_MAPPER: u32 = u32::MAX;
pub const CALLBACK_EVENT: u32 = 0x0005_0000;
pub const WHDR_DONE: u32 = 0x0000_0001;

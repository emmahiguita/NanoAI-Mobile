//! QUÉ HACE: Punto de entrada FFI (cdylib) para el runtime Rust de escritorio Windows.
//! CÓMO FUNCIONA: Expone símbolos C seguros con catch_unwind, envelopes JSON y liberación explícita.
//! POR QUÉ: Evita que pánicos crucen la frontera ABI o fuguen memoria hacia Flutter/Dart.

mod models;
mod models_dirs;
mod models_group;
mod screen;
mod speech;
mod store;
mod system;

use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use std::panic::{catch_unwind, AssertUnwindSafe};

use serde_json::{json, Value};

fn read_c_str(ptr: *const c_char) -> Result<String, String> {
    if ptr.is_null() {
        return Err("Puntero C nulo".into());
    }
    unsafe { CStr::from_ptr(ptr) }
        .to_str()
        .map(ToOwned::to_owned)
        .map_err(|e| format!("UTF-8 inválido: {e}"))
}

fn to_c_ptr(value: Value) -> *mut c_char {
    let text = value.to_string();
    CString::new(text)
        .unwrap_or_else(|_| {
            CString::new(r#"{"ok":false,"code":"NUL","error":"CString interior nul"}"#).unwrap()
        })
        .into_raw()
}

fn dispatch_json<F>(method: *const c_char, args_json: *const c_char, handler: F) -> *mut c_char
where
    F: FnOnce(&str, Value) -> Result<Value, (String, String)>,
{
    let wrapped = catch_unwind(AssertUnwindSafe(|| {
        let method_str = read_c_str(method).map_err(|e| ("BAD_ARG".to_string(), e))?;
        let raw_args = if args_json.is_null() {
            "{}".to_string()
        } else {
            read_c_str(args_json).map_err(|e| ("BAD_ARG".to_string(), e))?
        };
        let args: Value = if raw_args.trim().is_empty() {
            json!({})
        } else {
            serde_json::from_str(&raw_args)
                .map_err(|e| ("BAD_JSON".to_string(), format!("JSON inválido: {e}")))?
        };
        handler(&method_str, args)
    }));

    match wrapped {
        Ok(Ok(result)) => to_c_ptr(json!({ "ok": true, "result": result })),
        Ok(Err((code, error))) => to_c_ptr(json!({ "ok": false, "code": code, "error": error })),
        Err(_) => to_c_ptr(json!({
            "ok": false,
            "code": "RUST_PANIC",
            "error": "Pánico capturado en frontera FFI"
        })),
    }
}

/// Despacha métodos equivalentes a `com.nanoai/automation_store`.
#[no_mangle]
pub extern "C" fn nano_desktop_store_dispatch(
    method: *const c_char,
    args_json: *const c_char,
) -> *mut c_char {
    dispatch_json(method, args_json, store::dispatch)
}

/// Despacha métodos de voz, audio MCI y controles Win32 (`com.nanoai/speech`).
#[no_mangle]
pub extern "C" fn nano_desktop_speech_dispatch(
    method: *const c_char,
    args_json: *const c_char,
) -> *mut c_char {
    dispatch_json(method, args_json, speech::dispatch)
}

/// Nivel RMS instantáneo (0.0..1.0) del micrófono Win32 durante captura o escucha.
#[no_mangle]
pub extern "C" fn nano_desktop_speech_rms() -> f32 {
    catch_unwind(speech::capture::current_rms).unwrap_or(0.0)
}

/// Despacha consultas nativas de modelos GGUF y sonda TCP de endpoints locales PC.
#[no_mangle]
pub extern "C" fn nano_desktop_models_dispatch(
    method: *const c_char,
    args_json: *const c_char,
) -> *mut c_char {
    dispatch_json(method, args_json, models::dispatch)
}

/// Métricas reales de RAM y CPU Windows obtenidas vía `sysinfo`.
#[no_mangle]
pub extern "C" fn nano_desktop_metrics_json() -> *mut c_char {
    match catch_unwind(system::metrics_json) {
        Ok(val) => to_c_ptr(val),
        Err(_) => to_c_ptr(json!({ "ramTotalMb": 0 })),
    }
}

/// Captura la pantalla principal en formato `[u32 w][u32 h][BGRA...]` escalado a `max_dim`.
#[no_mangle]
pub extern "C" fn nano_desktop_capture_screen_bgra(
    max_dim: i32,
    out_len: *mut usize,
) -> *mut u8 {
    let res = catch_unwind(AssertUnwindSafe(|| screen::capture_screen_bgra(max_dim)));
    match res {
        Ok(Some(mut bytes)) if !bytes.is_empty() => {
            bytes.shrink_to_fit();
            let len = bytes.len();
            let ptr = bytes.as_mut_ptr();
            std::mem::forget(bytes);
            if !out_len.is_null() {
                unsafe { *out_len = len };
            }
            ptr
        }
        _ => {
            if !out_len.is_null() {
                unsafe { *out_len = 0 };
            }
            std::ptr::null_mut()
        }
    }
}

/// Libera cadenas C devueltas por funciones dispatch o métricas.
#[no_mangle]
pub extern "C" fn nano_desktop_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
            drop(CString::from_raw(ptr));
        }));
    }
}

/// Libera buffers binarios devueltos por `nano_desktop_capture_screen_bgra`.
#[no_mangle]
pub extern "C" fn nano_desktop_free_bytes(ptr: *mut u8, len: usize) {
    if !ptr.is_null() && len > 0 {
        let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
            drop(Vec::from_raw_parts(ptr, len, len));
        }));
    }
}

/// Libera recursos nativos activos (COM SAPI, micrófono waveIn, audio MCI).
#[no_mangle]
pub extern "C" fn nano_desktop_shutdown() {
    let _ = catch_unwind(speech::shutdown);
}

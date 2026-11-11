use adblock::{Engine, lists::{FilterSet, ParseOptions}, request::Request};
use std::{ffi::{CStr, CString, c_char}, panic::{catch_unwind, AssertUnwindSafe},
    sync::{Mutex, OnceLock}};

static ENGINE: OnceLock<Mutex<Option<Engine>>> = OnceLock::new();

/// Comparte el motor entre isolates y serializa consultas sin exponer punteros.
fn engine() -> &'static Mutex<Option<Engine>> {
    ENGINE.get_or_init(|| Mutex::new(None))
}

/// Lee cadenas UTF-8 prestadas por Dart únicamente durante la llamada FFI.
unsafe fn text<'a>(ptr: *const c_char) -> Option<&'a str> {
    if ptr.is_null() { return None; }
    unsafe { CStr::from_ptr(ptr) }.to_str().ok()
}

/// Compila antes de sustituir reglas; un error conserva el motor anterior.
/// Devuelve reglas WebKit cuando se solicitan, o [] en Android. Dart libera
/// el resultado mediante nano_adblock_free. Nunca desenrolla pánicos hacia FFI.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nano_adblock_load(
    rules: *const c_char, webkit: bool,
) -> *mut c_char {
    catch_unwind(AssertUnwindSafe(|| {
        let Some(rules) = (unsafe { text(rules) }) else { return std::ptr::null_mut(); };
        if rules.len() > 16 * 1024 * 1024 || rules.trim().is_empty() {
            return std::ptr::null_mut();
        }
        let mut filters = FilterSet::new(webkit);
        filters.add_filter_list(rules.to_owned(), ParseOptions::default());
        let json = if webkit {
            let Ok((converted, _)) = filters.clone().into_content_blocking() else {
                return std::ptr::null_mut();
            };
            // WebKit no admite una lista ilimitada; nunca se truncan excepciones.
            if converted.is_empty() || converted.len() > 150_000 {
                return std::ptr::null_mut();
            }
            let Ok(json) = serde_json::to_string(&converted) else {
                return std::ptr::null_mut();
            };
            json
        } else { "[]".to_owned() };
        let candidate = Engine::new_with_filter_set(filters);
        let Ok(result) = CString::new(json) else { return std::ptr::null_mut(); };
        let Ok(mut guard) = engine().lock() else { return std::ptr::null_mut(); };
        *guard = Some(candidate);
        result.into_raw()
    })).unwrap_or(std::ptr::null_mut())
}

/// Evalúa URL, origen, tipo y método; las excepciones ABP las resuelve Brave.
/// -1 indica indisponibilidad y permite que Dart aplique su respaldo local.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nano_adblock_check(
    url: *const c_char, source: *const c_char,
    kind: *const c_char, method: *const c_char,
) -> i32 {
    catch_unwind(AssertUnwindSafe(|| {
        let (Some(url), Some(source), Some(kind), Some(method)) =
            (unsafe { text(url) }, unsafe { text(source) },
             unsafe { text(kind) }, unsafe { text(method) }) else { return -1; };
        let Ok(request) = Request::new(url, source, kind, method) else { return 0; };
        let Ok(guard) = engine().lock() else { return -1; };
        let Some(engine) = guard.as_ref() else { return -1; };
        i32::from(engine.check_network_request(&request).should_block())
    })).unwrap_or(-1)
}

/// Libera exclusivamente cadenas creadas por nano_adblock_load.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nano_adblock_free(ptr: *mut c_char) {
    if !ptr.is_null() { drop(unsafe { CString::from_raw(ptr) }); }
}

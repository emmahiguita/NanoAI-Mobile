use adblock::{
    Engine,
    lists::{FilterSet, ParseOptions},
    request::Request,
    resources::{MimeType, Resource, ResourceType},
};
use std::{
    ffi::{CStr, CString, c_char},
    panic::{AssertUnwindSafe, catch_unwind},
    sync::{OnceLock, RwLock},
};

static ENGINE: OnceLock<RwLock<Option<Engine>>> = OnceLock::new();

/// Comparte el motor entre isolates permitiendo lecturas concurrentes sin bloqueo mutuo.
fn engine() -> &'static RwLock<Option<Engine>> {
    ENGINE.get_or_init(|| RwLock::new(None))
}

fn mk_res(name: &str, alias: &str, mime: MimeType, content: &str) -> Resource {
    Resource {
        name: name.into(),
        aliases: if alias.is_empty() { vec![] } else { vec![alias.into()] },
        kind: ResourceType::Mime(mime),
        content: content.into(),
        dependencies: vec![],
        permission: Default::default(),
    }
}

/// Recursos surrogate base (estilo Brave/uBO) para evitar rotura en `$redirect`.
fn core_resources() -> Vec<Resource> {
    vec![
        mk_res("noop.js", "noopjs", MimeType::ApplicationJavascript, "(function(){})()"),
        mk_res("noop.txt", "nooptext", MimeType::TextPlain, ""),
        mk_res("noop.css", "", MimeType::TextCss, ""),
        mk_res("1x1.gif", "", MimeType::ImageGif, "R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw=="),
        mk_res("noop-0.1s.mp3", "noopmp3-0.1s", MimeType::AudioMp3, ""),
    ]
}

/// Lee cadenas UTF-8 prestadas por Dart únicamente durante la llamada FFI.
unsafe fn text<'a>(ptr: *const c_char) -> Option<&'a str> {
    if ptr.is_null() { return None; }
    unsafe { CStr::from_ptr(ptr) }.to_str().ok()
}

/// Compila antes de sustituir reglas; conserva el motor previo si hay error.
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
            // Nunca abortar antes de cargar Engine: la cosmética adblock-rust debe seguir viva
            // incluso si WebKit limita las reglas de red. Tope seguro de 145k reglas (divididas en chunks en iOS).
            match filters.clone().into_content_blocking() {
                Ok((mut converted, _)) if !converted.is_empty() => {
                    if converted.len() > 145_000 {
                        converted.truncate(145_000);
                    }
                    serde_json::to_string(&converted).unwrap_or_else(|_| "[]".to_owned())
                }
                _ => "[]".to_owned(),
            }
        } else { "[]".to_owned() };
        let mut candidate = Engine::new_with_filter_set(filters);
        candidate.use_resources(core_resources());
        let Ok(result) = CString::new(json) else { return std::ptr::null_mut(); };
        let Ok(mut guard) = engine().write() else { return std::ptr::null_mut(); };
        *guard = Some(candidate);
        result.into_raw()
    })).unwrap_or(std::ptr::null_mut())
}

/// Evalúa URL, origen, tipo y método con lectura concurrente (`RwLock::read`).
/// Devuelve 1 si bloquea/redirige, 0 si permite, -1 si el motor no está cargado.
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
        let Ok(guard) = engine().read() else { return -1; };
        let Some(engine) = guard.as_ref() else { return -1; };
        let res = engine.check_network_request(&request);
        i32::from(res.should_block() || res.redirect.is_some())
    })).unwrap_or(-1)
}

/// Devuelve CSS cosmético, scriptlets y acciones procedurales para [url] en JSON.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nano_adblock_cosmetic(url: *const c_char) -> *mut c_char {
    catch_unwind(AssertUnwindSafe(|| {
        let Some(url) = (unsafe { text(url) }) else { return std::ptr::null_mut(); };
        let Ok(guard) = engine().read() else { return std::ptr::null_mut(); };
        let Some(engine) = guard.as_ref() else { return std::ptr::null_mut(); };
        let res = engine.url_cosmetic_resources(url);
        if res.hide_selectors.is_empty() && res.injected_script.is_empty() && res.procedural_actions.is_empty() {
            return std::ptr::null_mut();
        }
        let selectors: Vec<String> = res.hide_selectors.into_iter().take(1500).collect();
        let procedural: Vec<String> = res.procedural_actions.into_iter().take(120).collect();
        let payload = serde_json::json!({
            "selectors": selectors,
            "script": res.injected_script,
            "procedural": procedural,
            "generichide": res.generichide,
        });
        let Ok(json) = serde_json::to_string(&payload) else { return std::ptr::null_mut(); };
        CString::new(json).map(CString::into_raw).unwrap_or(std::ptr::null_mut())
    })).unwrap_or(std::ptr::null_mut())
}

/// Libera exclusivamente cadenas creadas por nano_adblock_load / nano_adblock_cosmetic.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nano_adblock_free(ptr: *mut c_char) {
    if !ptr.is_null() { drop(unsafe { CString::from_raw(ptr) }); }
}

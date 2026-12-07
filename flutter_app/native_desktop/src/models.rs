//! QUÉ HACE: Escáner universal nativo Rust de todos los modelos IA locales y sonda TCP de servidores.
//! CÓMO FUNCIONA: Recorre raíces descubiertas en `models_dirs`, valida cabecera binaria `GGUF`,
//!   clasifica formatos (`gguf`, `litert`, `mnn`, `safetensors`, `onnx`, `ggml`, `ollama`) y sondea puertos.
//! POR QUÉ EXISTE: Ejecuta 100% del descubrimiento de modelos en Rust fuera del hilo UI (< 195 líneas).

use std::collections::HashSet;
use std::fs::{self, File};
use std::io::Read;
use std::path::Path;
use std::thread;

use serde_json::{json, Value};

use crate::models_dirs::{
    classify_source, max_depth_for_root, scan_ollama_manifests, should_skip_dir,
    universal_model_roots,
};
use crate::models_group::{consolidate_sharded_models, probe_local_endpoints};

const MAX_FOUND_MODELS: usize = 256;
const MIN_GGUF_MODEL_BYTES: u64 = 5 * 1024 * 1024;
const MIN_GGML_BIN_BYTES: u64 = 20 * 1024 * 1024;

fn is_valid_gguf_header(path: &Path) -> bool {
    let Ok(mut f) = File::open(path) else { return false };
    let mut magic = [0u8; 4];
    f.read_exact(&mut magic).is_ok() && &magic == b"GGUF"
}

/// Detecta el formato real del archivo de modelo a partir de extensión y heurística segura.
/// Descarta vocabularios de prueba (`ggml-vocab-*`), temporales (`_tmp`, `.part`) y GGUF < 5 MB.
fn detect_format(path: &Path, size: u64) -> Option<&'static str> {
    let ext = path.extension().and_then(|e| e.to_str())?.to_ascii_lowercase();
    let lower_name = path
        .file_name()
        .and_then(|n| n.to_str())
        .unwrap_or("")
        .to_ascii_lowercase();
    if lower_name.contains("_tmp.")
        || lower_name.starts_with("tmp_")
        || lower_name.ends_with(".part")
        || lower_name.ends_with(".download")
    {
        return None;
    }
    match ext.as_str() {
        "gguf" => {
            if lower_name.starts_with("ggml-vocab-")
                || lower_name.starts_with("vocab-")
                || size < MIN_GGUF_MODEL_BYTES
            {
                None
            } else {
                Some("gguf")
            }
        }
        "safetensors" => Some("safetensors"),
        "onnx" => Some("onnx"),
        "task" | "litertlm" | "tflite" => Some("litert"),
        "mnn" => Some("mnn"),
        "bin" if size >= MIN_GGML_BIN_BYTES => {
            let looks_like_model = [
                "whisper", "ggml", "model", "qwen", "llama", "gemma", "deepseek", "phi", "mistral",
            ]
            .iter()
            .any(|k| lower_name.contains(k));
            if looks_like_model { Some("ggml") } else { None }
        }
        _ => None,
    }
}

fn walk_universal(dir: &Path, depth: usize, max_depth: usize, out: &mut Vec<Value>) {
    if depth > max_depth || out.len() >= MAX_FOUND_MODELS {
        return;
    }
    let Ok(entries) = fs::read_dir(dir) else { return };
    for entry in entries.flatten() {
        if out.len() >= MAX_FOUND_MODELS {
            break;
        }
        let path = entry.path();
        if path.is_dir() {
            let dir_name = entry.file_name().to_string_lossy().to_string();
            if !should_skip_dir(&dir_name) {
                walk_universal(&path, depth + 1, max_depth, out);
            }
            continue;
        }
        let size = entry.metadata().map(|m| m.len()).unwrap_or(0);
        if size < 24 {
            continue;
        }
        let Some(format) = detect_format(&path, size) else { continue };
        let valid_gguf = format == "gguf" && is_valid_gguf_header(&path);
        let name = path
            .file_name()
            .and_then(|n| n.to_str())
            .unwrap_or("model")
            .to_string();
        out.push(json!({
            "name": name,
            "path": path.to_string_lossy(),
            "sizeBytes": size,
            "format": format,
            "source": classify_source(&path),
            "validGguf": valid_gguf,
            "usable": valid_gguf,
        }));
    }
}

/// Escanea en paralelo (`std::thread::scope`) todas las raíces buscando modelos IA reales.
pub fn scan_universal_models(extra_dirs: &[String]) -> Value {
    let roots = universal_model_roots(extra_dirs);
    let per_root: Vec<Vec<Value>> = thread::scope(|s| {
        let handles: Vec<_> = roots
            .iter()
            .map(|root| {
                s.spawn(move || {
                    let mut local = Vec::new();
                    walk_universal(root, 0, max_depth_for_root(root), &mut local);
                    local
                })
            })
            .collect();
        handles
            .into_iter()
            .map(|h| h.join().unwrap_or_default())
            .collect()
    });
    let mut seen = HashSet::new();
    let mut found = Vec::new();
    for item in per_root.into_iter().flatten() {
        if let Some(p) = item.get("path").and_then(Value::as_str) {
            let key = fs::canonicalize(p)
                .unwrap_or_else(|_| Path::new(p).to_path_buf())
                .to_string_lossy()
                .to_ascii_lowercase();
            if seen.insert(key) {
                found.push(item);
            }
        }
    }
    scan_ollama_manifests(&mut seen, &mut found);
    let found = consolidate_sharded_models(found);
    let scanned_roots: Vec<String> = roots
        .iter()
        .map(|p| p.to_string_lossy().to_string())
        .collect();
    json!({
        "models": found,
        "count": found.len(),
        "scannedRoots": scanned_roots,
        "engine": "rust_universal_v3_parallel",
    })
}

/// Despacha consultas del subsistema de modelos nativos PC (`scanAll`, `scanGguf`, `probeEndpoints`).
pub fn dispatch(method: &str, args: Value) -> Result<Value, (String, String)> {
    match method {
        "scanAll" | "scanGguf" => {
            let extra: Vec<String> = args
                .get("dirs")
                .and_then(Value::as_array)
                .map(|arr| {
                    arr.iter()
                        .filter_map(Value::as_str)
                        .map(ToOwned::to_owned)
                        .collect()
                })
                .unwrap_or_default();
            Ok(scan_universal_models(&extra))
        }
        "probeEndpoints" => Ok(probe_local_endpoints()),
        other => Err((
            "UNSUPPORTED".into(),
            format!("Método de modelos no soportado: {other}"),
        )),
    }
}

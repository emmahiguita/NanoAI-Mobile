//! QUÉ HACE: Descubre directorios universales de modelos IA en Windows/PC y lee manifiestos Ollama.
//! CÓMO FUNCIONA: Combina variables de entorno, rutas estándar de runtimes (NanoAI, LM Studio,
//!   HuggingFace, Ollama, GPT4All, Jan) y unidades montadas, deduplicando por ruta canónica.
//! POR QUÉ EXISTE: Mantiene `models.rs` por debajo de 200 líneas (SRP) y evita rutas hardcodeadas.

use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};

use serde_json::{json, Value};

/// Devuelve la profundidad máxima segura por raíz: profunda en carpetas dedicadas a modelos
/// y superficial (profundidad 2) en `Downloads` o `Desktop` para evitar recorrer repositorios.
pub fn max_depth_for_root(root: &Path) -> usize {
    let lower = root.to_string_lossy().to_ascii_lowercase();
    if lower.ends_with("\\downloads")
        || lower.ends_with("/downloads")
        || lower.ends_with("\\desktop")
        || lower.ends_with("/desktop")
    {
        2
    } else {
        5
    }
}

/// Carpetas ruidosas del sistema/build que nunca deben recorrerse recursivamente.
pub fn should_skip_dir(name: &str) -> bool {
    matches!(
        name.to_ascii_lowercase().as_str(),
        "windows" | "program files" | "program files (x86)" | "node_modules" | ".git"
            | "target" | "build" | "$recycle.bin" | "system volume information" | "blobs"
            | "venv" | ".venv" | "__pycache__"
    )
}

/// Clasifica el origen legible de un archivo de modelo a partir de su ruta en disco.
pub fn classify_source(path: &Path) -> &'static str {
    let lower = path.to_string_lossy().to_ascii_lowercase();
    if lower.contains("lm-studio") || lower.contains(".lmstudio") || lower.contains("lmstudio") {
        "LM Studio"
    } else if lower.contains("huggingface") {
        "HuggingFace"
    } else if lower.contains("ollama") {
        "Ollama"
    } else if lower.contains("gpt4all") {
        "GPT4All"
    } else if lower.contains("\\jan\\") || lower.contains("/jan/") {
        "Jan"
    } else if lower.contains("nanoai") {
        "NanoAI"
    } else {
        "Disco local"
    }
}

/// Reúne todas las raíces reales de modelos existentes en el dispositivo sin duplicados.
pub fn universal_model_roots(extra_dirs: &[String]) -> Vec<PathBuf> {
    let mut candidates = Vec::new();
    for env_key in [
        "NANOAI_MODELS_DIR",
        "OLLAMA_MODELS",
        "HF_HOME",
        "HUGGINGFACE_HUB_CACHE",
        "LMSTUDIO_MODELS",
    ] {
        if let Ok(val) = std::env::var(env_key) {
            if !val.trim().is_empty() {
                candidates.push(PathBuf::from(val.trim()));
            }
        }
    }
    if let Ok(profile) = std::env::var("USERPROFILE") {
        let base = PathBuf::from(profile);
        candidates.extend([
            base.join(".nanoai").join("models"),
            base.join(".lmstudio").join("models"),
            base.join(".cache").join("lm-studio").join("models"),
            base.join(".cache").join("huggingface").join("hub"),
            base.join(".ollama").join("models"),
            base.join("Models"),
            base.join("Downloads"),
            base.join("Documents").join("NanoAI").join("models"),
            base.join("Desktop"),
        ]);
    }
    if let Ok(local) = std::env::var("LOCALAPPDATA") {
        let l = PathBuf::from(local);
        candidates.extend([
            l.join("NanoAI").join("models"),
            l.join("Programs").join("NanoAI").join("models"),
            l.join("nomic.ai").join("GPT4All"),
        ]);
    }
    if let Ok(roaming) = std::env::var("APPDATA") {
        candidates.push(PathBuf::from(roaming).join("Jan").join("data").join("models"));
    }
    for drive in ["C:\\", "D:\\", "E:\\", "F:\\"] {
        let root = PathBuf::from(drive);
        if root.is_dir() {
            candidates.push(root.join("Models"));
            candidates.push(root.join("AI").join("models"));
            candidates.push(root.join("Ollama").join("models"));
            candidates.push(root.join("LMStudio").join("models"));
        }
    }
    for raw in extra_dirs {
        let trimmed = raw.trim();
        if !trimmed.is_empty() {
            candidates.push(PathBuf::from(trimmed));
        }
    }
    let mut seen = HashSet::new();
    let mut out = Vec::new();
    for dir in candidates {
        if !dir.is_dir() {
            continue;
        }
        let key = fs::canonicalize(&dir)
            .unwrap_or_else(|_| dir.clone())
            .to_string_lossy()
            .to_ascii_lowercase();
        if seen.insert(key) {
            out.push(dir);
        }
    }
    out
}

/// Lee manifiestos locales de Ollama (`manifests/registry.ollama.ai/library/<modelo>/<tag>`).
pub fn scan_ollama_manifests(seen_paths: &mut HashSet<String>, out: &mut Vec<Value>) {
    let mut ollama_dirs = Vec::new();
    if let Ok(custom) = std::env::var("OLLAMA_MODELS") {
        if !custom.trim().is_empty() {
            ollama_dirs.push(PathBuf::from(custom));
        }
    }
    if let Ok(profile) = std::env::var("USERPROFILE") {
        ollama_dirs.push(PathBuf::from(profile).join(".ollama").join("models"));
    }
    for root in ollama_dirs {
        let library = root
            .join("manifests")
            .join("registry.ollama.ai")
            .join("library");
        let Ok(models) = fs::read_dir(&library) else { continue };
        for model_entry in models.flatten() {
            let model_name = model_entry.file_name().to_string_lossy().to_string();
            let Ok(tags) = fs::read_dir(model_entry.path()) else { continue };
            for tag_entry in tags.flatten() {
                let tag_path = tag_entry.path();
                if !tag_path.is_file() {
                    continue;
                }
                let key = fs::canonicalize(&tag_path)
                    .unwrap_or_else(|_| tag_path.clone())
                    .to_string_lossy()
                    .to_ascii_lowercase();
                if !seen_paths.insert(key) {
                    continue;
                }
                let tag = tag_entry.file_name().to_string_lossy().to_string();
                let size_bytes = parse_ollama_manifest_size(&tag_path);
                out.push(json!({
                    "name": format!("{model_name}:{tag}"),
                    "path": tag_path.to_string_lossy(),
                    "sizeBytes": size_bytes,
                    "format": "ollama",
                    "source": "Ollama",
                    "validGguf": false,
                    "usable": false,
                }));
            }
        }
    }
}

fn parse_ollama_manifest_size(path: &Path) -> u64 {
    let Ok(raw) = fs::read_to_string(path) else { return 0 };
    let Ok(v) = serde_json::from_str::<Value>(&raw) else { return 0 };
    v.get("layers")
        .and_then(Value::as_array)
        .map(|layers| {
            layers
                .iter()
                .filter_map(|l| l.get("size").and_then(Value::as_u64))
                .sum()
        })
        .unwrap_or(0)
}

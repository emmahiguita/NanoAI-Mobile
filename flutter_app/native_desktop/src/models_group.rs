//! QUÉ HACE: Agrupa fragmentos multi-archivo (`.safetensors` particionados y paquetes `.mnn`)
//!   ubicados en la misma carpeta en una sola entrada de modelo con su tamaño total real.
//! CÓMO FUNCIONA: Consolida por `(directorio_padre, formato)` cuando hay >= 2 shards `safetensors`
//!   o `mnn`, usando el nombre de la carpeta padre como identificador legible del paquete.
//! POR QUÉ EXISTE: Evita listar 3–6 subarchivos internos como modelos independientes (< 100 líneas).

use std::collections::HashMap;
use std::net::{SocketAddr, TcpStream};
use std::path::Path;
use std::thread;
use std::time::Duration;

use serde_json::{json, Value};

/// Sondea en paralelo (<= 100 ms total) todos los servidores locales de inferencia.
pub fn probe_local_endpoints() -> Value {
    let targets = [
        ("ollama", "Ollama", "127.0.0.1:11434", "http://127.0.0.1:11434/v1"),
        ("lm_studio", "LM Studio", "127.0.0.1:1234", "http://127.0.0.1:1234/v1"),
        ("llama_server", "llama.cpp", "127.0.0.1:8080", "http://127.0.0.1:8080"),
        ("vllm", "vLLM", "127.0.0.1:8000", "http://127.0.0.1:8000/v1"),
        ("nanoruntime", "NanoRuntime", "127.0.0.1:8085", "http://127.0.0.1:8085"),
    ];
    let timeout = Duration::from_millis(100);
    let results: Vec<Value> = thread::scope(|s| {
        let handles: Vec<_> = targets
            .iter()
            .map(|&(id, label, addr_str, url)| {
                s.spawn(move || {
                    let online = addr_str
                        .parse::<SocketAddr>()
                        .ok()
                        .and_then(|addr| TcpStream::connect_timeout(&addr, timeout).ok())
                        .is_some();
                    json!({ "id": id, "label": label, "url": url, "online": online })
                })
            })
            .collect();
        handles.into_iter().filter_map(|h| h.join().ok()).collect()
    });
    json!({ "endpoints": results })
}

/// Consolida shards `safetensors` y paquetes `mnn` por carpeta padre preservando el resto intacto.
pub fn consolidate_sharded_models(items: Vec<Value>) -> Vec<Value> {
    let mut passthrough = Vec::new();
    let mut groups: HashMap<(String, String), Vec<Value>> = HashMap::new();

    for item in items {
        let format = item.get("format").and_then(Value::as_str).unwrap_or("");
        let path_str = item.get("path").and_then(Value::as_str).unwrap_or("");
        if matches!(format, "safetensors" | "mnn") && !path_str.is_empty() {
            if let Some(parent) = Path::new(path_str).parent() {
                let key = (
                    parent.to_string_lossy().to_ascii_lowercase(),
                    format.to_string(),
                );
                groups.entry(key).or_default().push(item);
                continue;
            }
        }
        passthrough.push(item);
    }

    for ((_, format), group) in groups {
        if group.len() == 1 {
            passthrough.push(group.into_iter().next().unwrap());
            continue;
        }
        let first = &group[0];
        let first_path = first.get("path").and_then(Value::as_str).unwrap_or("");
        let parent = Path::new(first_path).parent();
        let pkg_name = parent
            .and_then(|p| p.file_name())
            .and_then(|n| n.to_str())
            .filter(|n| !n.is_empty())
            .unwrap_or("Paquete local");
        let total_size: u64 = group
            .iter()
            .filter_map(|v| v.get("sizeBytes").and_then(Value::as_u64))
            .sum();
        if total_size == 0 || pkg_name.starts_with('.') {
            continue;
        }
        let source = first
            .get("source")
            .and_then(Value::as_str)
            .unwrap_or("Disco local");
        let dir_path = parent
            .map(|p| p.to_string_lossy().to_string())
            .unwrap_or_else(|| first_path.to_string());
        passthrough.push(json!({
            "name": format!("{pkg_name} ({} archivos)", group.len()),
            "path": dir_path,
            "sizeBytes": total_size,
            "format": format,
            "source": source,
            "validGguf": false,
            "usable": false,
        }));
    }

    passthrough
}

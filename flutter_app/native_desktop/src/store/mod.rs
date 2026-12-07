//! QUÉ HACE: Núcleo de persistencia atómica para `com.nanoai/automation_store` en Windows.
//! CÓMO FUNCIONA: Mantiene estado tipado bajo Mutex, persiste con escritura temporal + rename.
//! POR QUÉ: Sustituye SQLite de Android con almacenamiento durable rápido y sin corrupción.

pub mod conversations;
pub mod history;
pub mod occurrences;
pub mod persona;
pub mod persona_examples;
pub mod personalization;

use std::collections::BTreeMap;
use std::fs;
use std::path::PathBuf;
use std::sync::{Mutex, OnceLock};
use std::time::{SystemTime, UNIX_EPOCH};

use serde::{Deserialize, Serialize};
use serde_json::{json, Map, Value};

pub type StoreResult = Result<Value, (String, String)>;
type MapObj = Map<String, Value>;

#[derive(Debug, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct StoreState {
    pub sections: BTreeMap<String, String>,
    pub personas: BTreeMap<String, Value>,
    pub relationships: BTreeMap<String, Value>,
    pub examples: Vec<Value>,
    pub personalization: MapObj,
    pub memories: BTreeMap<String, Value>,
    pub turn_states: BTreeMap<String, Value>,
    pub conv_assignments: BTreeMap<String, Value>,
    pub conv_messages: BTreeMap<String, Vec<Value>>,
    pub conv_states: BTreeMap<String, Value>,
    pub canonical_messages: BTreeMap<String, Vec<Value>>,
    pub coverage: BTreeMap<String, Value>,
    pub sync_cursors: BTreeMap<String, Value>,
    pub web_history: Vec<Value>,
    pub occurrences: BTreeMap<String, Value>,
    pub pipeline_events: Vec<Value>,
    pub import_batches: BTreeMap<String, String>,
    pub next_id: i64,
}

pub struct StoreManager {
    path: PathBuf,
    pub state: StoreState,
}

static MANAGER: OnceLock<Mutex<StoreManager>> = OnceLock::new();

pub fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_millis() as i64)
        .unwrap_or(0)
}

pub fn str_arg(args: &Value, key: &str) -> String {
    args.get(key)
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string()
}

pub fn i64_arg(args: &Value, key: &str, default: i64) -> i64 {
    args.get(key).and_then(Value::as_i64).unwrap_or(default)
}

pub fn entity_map(args: &Value, wrapper_key: &str) -> MapObj {
    if let Some(inner) = args.get(wrapper_key).and_then(Value::as_object) {
        return inner.clone();
    }
    args.as_object().cloned().unwrap_or_default()
}

fn resolve_store_path() -> PathBuf {
    let base = std::env::var_os("LOCALAPPDATA")
        .map(PathBuf::from)
        .unwrap_or_else(std::env::temp_dir);
    base.join("NanoAI").join("automation_store_v1.json")
}

impl StoreManager {
    fn load() -> Self {
        let path = resolve_store_path();
        let state = fs::read_to_string(&path)
            .ok()
            .and_then(|raw| serde_json::from_str::<StoreState>(&raw).ok())
            .unwrap_or_default();
        Self { path, state }
    }

    pub fn save(&self) -> Result<(), (String, String)> {
        if let Some(parent) = self.path.parent() {
            fs::create_dir_all(parent)
                .map_err(|e| ("IO_ERR".into(), format!("create_dir_all falló: {e}")))?;
        }
        let body = serde_json::to_vec_pretty(&self.state)
            .map_err(|e| ("SERDE_ERR".into(), format!("Serialización falló: {e}")))?;
        let tmp = self.path.with_extension("json.tmp");
        fs::write(&tmp, &body)
            .map_err(|e| ("IO_ERR".into(), format!("write tmp falló: {e}")))?;
        if self.path.exists() {
            let _ = fs::remove_file(&self.path);
        }
        fs::rename(&tmp, &self.path)
            .map_err(|e| ("IO_ERR".into(), format!("rename atómico falló: {e}")))?;
        Ok(())
    }
}

/// Punto único de despacho para operaciones de `com.nanoai/automation_store`.
pub fn dispatch(method: &str, args: Value) -> StoreResult {
    let lock = MANAGER.get_or_init(|| Mutex::new(StoreManager::load()));
    let mut mgr = lock
        .lock()
        .map_err(|_| ("LOCK_ERR".to_string(), "Mutex envenenado en StoreManager".to_string()))?;

    match method {
        "loadAll" => Ok(json!(mgr.state.sections)),
        "get" => {
            let key = str_arg(&args, "key");
            Ok(mgr
                .state
                .sections
                .get(&key)
                .cloned()
                .map(Value::String)
                .unwrap_or(Value::Null))
        }
        "put" => {
            let key = str_arg(&args, "key");
            let raw = str_arg(&args, "json");
            if key.is_empty() || key.len() > 128 || raw.len() > 4_194_304 {
                return Ok(Value::Bool(false));
            }
            mgr.state.sections.insert(key, raw);
            mgr.save()?;
            Ok(Value::Bool(true))
        }
        "appendEvent" => {
            let conv_id = str_arg(&args, "convId");
            let kind = str_arg(&args, "kind");
            let detail = str_arg(&args, "detail");
            mgr.state.pipeline_events.push(json!({
                "convId": conv_id,
                "kind": kind,
                "detail": detail,
                "atMs": now_ms(),
            }));
            if mgr.state.pipeline_events.len() > 500 {
                let drop_n = mgr.state.pipeline_events.len() - 500;
                mgr.state.pipeline_events.drain(..drop_n);
            }
            mgr.save()?;
            Ok(Value::Bool(true))
        }
        m if m.starts_with("personalization")
            || m.starts_with("personalLearning")
            || m.starts_with("personal") =>
        {
            if m.starts_with("personalization") || m.starts_with("personalLearning") {
                personalization::handle(m, &args, &mut mgr)
            } else {
                persona::handle(m, &args, &mut mgr)
            }
        }
        m if m.starts_with("example") => persona_examples::handle(m, &args, &mut mgr),
        m if m.starts_with("persona") || m.starts_with("relationship") => {
            persona::handle(m, &args, &mut mgr)
        }
        m if m.starts_with("occurrence") => occurrences::handle(m, &args, &mut mgr),
        _ => conversations::handle(method, &args, &mut mgr),
    }
}

//! QUÉ HACE: Almacenamiento paginado de historial web y endpoints read-only de historial.
//! CÓMO FUNCIONA: Mantiene ring buffer de hasta 200 entradas web con paginación inversa.
//! POR QUÉ: Mantiene `conversations.rs` acotado por debajo del límite estricto < 200 líneas.

use serde_json::{json, Value};

use super::{entity_map, i64_arg, now_ms, StoreManager, StoreResult};

const MAX_WEB_HISTORY: usize = 200;

pub fn handle(method: &str, args: &Value, mgr: &mut StoreManager) -> StoreResult {
    match method {
        "webHistoryAppend" => append_web_history(args, mgr),
        "webHistoryPage" => Ok(page_web_history(args, mgr)),
        "notificationHistoryList" | "notificationHistoryMessages" => Ok(Value::Array(Vec::new())),
        "notificationHistoryPage" | "whatsappMediaScan" | "whatsappMediaPage" => {
            Ok(json!({ "rows": [], "hasMore": false }))
        }
        "whatsappMediaThumbnail" => Ok(Value::Null),
        "whatsappMediaOpen" => Ok(Value::Bool(false)),
        other => Err(("UNIMPLEMENTED".into(), format!("Método store desconocido: {other}"))),
    }
}

fn append_web_history(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let mut row = entity_map(args, "row");
    row.entry("visitedAtMs").or_insert_with(|| json!(now_ms()));
    mgr.state.web_history.push(Value::Object(row));
    if mgr.state.web_history.len() > MAX_WEB_HISTORY {
        let drop_n = mgr.state.web_history.len() - MAX_WEB_HISTORY;
        mgr.state.web_history.drain(..drop_n);
    }
    mgr.save()?;
    Ok(Value::Bool(true))
}

fn page_web_history(args: &Value, mgr: &StoreManager) -> Value {
    let limit = i64_arg(args, "limit", 40).clamp(1, 200) as usize;
    let offset = i64_arg(args, "offset", 0).max(0) as usize;
    let rev: Vec<Value> = mgr.state.web_history.iter().rev().cloned().collect();
    let end = (offset + limit).min(rev.len());
    let rows = if offset < rev.len() { rev[offset..end].to_vec() } else { Vec::new() };
    json!({ "rows": rows, "hasMore": end < rev.len() })
}

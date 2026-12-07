//! QUÉ HACE: Gestión y búsqueda léxica de ejemplos de estilo del Agente Personal.
//! CÓMO FUNCIONA: Mantiene lista de pares entrada/respuesta con tokens normalizados.
//! POR QUÉ: Separa ejemplos de perfiles/memorias manteniendo archivos < 200 líneas.

use std::collections::BTreeSet;

use serde_json::{json, Value};

use super::{entity_map, i64_arg, now_ms, str_arg, StoreManager, StoreResult};

pub fn handle(method: &str, args: &Value, mgr: &mut StoreManager) -> StoreResult {
    match method {
        "exampleAdd" => add_example(args, mgr),
        "exampleUpdate" => update_example(args, mgr),
        "exampleList" => Ok(Value::Array(list_examples(args, mgr))),
        "exampleDelete" => {
            let id = i64_arg(args, "id", -1);
            let before = mgr.state.examples.len();
            mgr.state.examples.retain(|e| e.get("id").and_then(Value::as_i64) != Some(id));
            let changed = mgr.state.examples.len() != before;
            if changed {
                mgr.save()?;
            }
            Ok(Value::Bool(changed))
        }
        "exampleSearch" => Ok(Value::Array(search_examples(args, mgr))),
        other => Err(("UNIMPLEMENTED".into(), format!("Método example desconocido: {other}"))),
    }
}

fn add_example(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    mgr.state.next_id = mgr.state.next_id.saturating_add(1).max(1);
    let id = mgr.state.next_id;
    let mut item = entity_map(args, "example");
    item.insert("id".into(), json!(id));
    item.entry("personaKey").or_insert_with(|| Value::String("owner".into()));
    item.entry("updatedAtMs").or_insert_with(|| json!(now_ms()));
    mgr.state.examples.push(Value::Object(item));
    mgr.save()?;
    Ok(json!(id))
}

fn update_example(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let id = i64_arg(args, "id", -1);
    let Some(existing) = mgr.state.examples.iter_mut().find(|e| e.get("id").and_then(Value::as_i64) == Some(id)) else {
        return Ok(Value::Bool(false));
    };
    if let Some(obj) = existing.as_object_mut() {
        for field in ["body", "incomingText", "toneJson", "scopeKey", "source"] {
            if let Some(v) = args.get(field) {
                let target_k = if field == "scopeKey" { "personaKey" } else { field };
                obj.insert(target_k.into(), v.clone());
            }
        }
        obj.insert("updatedAtMs".into(), json!(now_ms()));
    }
    mgr.save()?;
    Ok(Value::Bool(true))
}

fn list_examples(args: &Value, mgr: &StoreManager) -> Vec<Value> {
    let scope = str_arg(args, "scopeKey");
    let offset = i64_arg(args, "offset", 0).max(0) as usize;
    let limit = i64_arg(args, "limit", 200).clamp(1, 500) as usize;
    mgr.state
        .examples
        .iter()
        .rev()
        .filter(|e| scope.is_empty() || e.get("personaKey").and_then(Value::as_str) == Some(&scope))
        .skip(offset)
        .take(limit)
        .cloned()
        .collect()
}

fn tokenize(text: &str) -> BTreeSet<String> {
    text.split(|c: char| !c.is_alphanumeric())
        .map(|s| s.trim().to_lowercase())
        .filter(|s| s.len() >= 2)
        .collect()
}

fn search_examples(args: &Value, mgr: &StoreManager) -> Vec<Value> {
    let q_tokens = tokenize(&str_arg(args, "query"));
    let scope = str_arg(args, "scopeKey");
    let limit = i64_arg(args, "limit", 4).clamp(1, 50) as usize;
    let mut scored: Vec<(i64, Value)> = mgr
        .state
        .examples
        .iter()
        .filter_map(|e| {
            let pkey = e.get("personaKey").and_then(Value::as_str).unwrap_or("");
            let same_scope = !scope.is_empty() && pkey == scope;
            let doc = format!(
                "{} {}",
                e.get("incomingText").and_then(Value::as_str).unwrap_or(""),
                e.get("body").and_then(Value::as_str).unwrap_or("")
            );
            let overlap = q_tokens.intersection(&tokenize(&doc)).count() as i64;
            let score = overlap * 10 + if same_scope { 4 } else { 0 };
            (score > 0 || q_tokens.is_empty()).then(|| (score, e.clone()))
        })
        .collect();
    scored.sort_by(|a, b| b.0.cmp(&a.0));
    scored.into_iter().take(limit).map(|(_, v)| v).collect()
}

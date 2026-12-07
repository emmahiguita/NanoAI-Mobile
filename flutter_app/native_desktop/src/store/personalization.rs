//! QUÉ HACE: Aprendizaje pasivo SHA-256 e importación batch de personalización.
//! CÓMO FUNCIONA: Observa patrones en `learning_observation` (TTL 14 días, max 90) y lotes.
//! POR QUÉ: Completa `PersonaRepositoryMemories` en escritorio sin cruzar el límite de líneas.

use serde_json::{json, Value};
use sha2::{Digest, Sha256};

use super::{i64_arg, now_ms, str_arg, StoreManager, StoreResult};

const LEARNING_SECTION: &str = "learning_observation";
const LEARNING_TTL_MS: i64 = 14 * 24 * 60 * 60 * 1000;
const LEARNING_MAX_ROWS: usize = 90;

pub fn handle(method: &str, args: &Value, mgr: &mut StoreManager) -> StoreResult {
    match method {
        "personalLearningObserve" => observe_learning(args, mgr),
        "personalLearningClear" => clear_learning(args, mgr),
        "personalizationGet" => Ok(Value::Object(mgr.state.personalization.clone())),
        "personalizationPut" => {
            if let Some(obj) = args.as_object() {
                for (k, v) in obj {
                    mgr.state.personalization.insert(k.clone(), v.clone());
                }
                mgr.save()?;
            }
            Ok(Value::Bool(true))
        }
        "personalizationImport" => import_batch(args, mgr),
        "personalizationSummary" => Ok(json!({
            "personas": mgr.state.personas.len(),
            "relationships": mgr.state.relationships.len(),
            "examples": mgr.state.examples.len(),
            "memories": mgr.state.memories.len(),
            "batches": mgr.state.import_batches.len(),
        })),
        "personalizationDeleteBatch" => {
            let batch_id = str_arg(args, "batchId");
            let existed = mgr.state.import_batches.remove(&batch_id).is_some();
            if existed {
                mgr.save()?;
            }
            Ok(json!(if existed { 1 } else { 0 }))
        }
        "personalizationHistory" => {
            let key = i64_arg(args, "id", -1).to_string();
            Ok(mgr
                .state
                .import_batches
                .get(&key)
                .cloned()
                .map(Value::String)
                .unwrap_or(Value::Null))
        }
        other => Err(("UNIMPLEMENTED".into(), format!("Método personalization no soportado: {other}"))),
    }
}

fn observe_learning(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let now = now_ms();
    let cutoff = now - LEARNING_TTL_MS;
    let raw_prev = mgr
        .state
        .sections
        .get(LEARNING_SECTION)
        .cloned()
        .unwrap_or_else(|| "[]".into());
    let mut rows: Vec<Value> = serde_json::from_str(&raw_prev).unwrap_or_default();
    rows.retain(|r| r.get("updatedAtMs").and_then(Value::as_i64).unwrap_or(0) >= cutoff);

    let pattern = str_arg(args, "pattern");
    let response = str_arg(args, "response");
    let fp = format!("{:x}", Sha256::digest(pattern.trim().to_lowercase().as_bytes()));
    let mut count = 1i64;
    if let Some(existing) = rows
        .iter_mut()
        .find(|r| r.get("fingerprint").and_then(Value::as_str) == Some(&fp))
    {
        if let Some(obj) = existing.as_object_mut() {
            count = obj.get("count").and_then(Value::as_i64).unwrap_or(1) + 1;
            obj.insert("count".into(), json!(count));
            obj.insert("response".into(), Value::String(response));
            obj.insert("updatedAtMs".into(), json!(now));
        }
    } else {
        rows.push(json!({
            "fingerprint": fp,
            "pattern": pattern,
            "response": response,
            "count": 1,
            "updatedAtMs": now,
        }));
    }
    if rows.len() > LEARNING_MAX_ROWS {
        let drop_n = rows.len() - LEARNING_MAX_ROWS;
        rows.drain(..drop_n);
    }
    mgr.state.sections.insert(
        LEARNING_SECTION.into(),
        serde_json::to_string(&rows).unwrap_or_else(|_| "[]".into()),
    );
    mgr.save()?;
    Ok(json!(count))
}

fn clear_learning(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let pattern = str_arg(args, "pattern");
    if pattern.is_empty() {
        mgr.state.sections.insert(LEARNING_SECTION.into(), "[]".into());
    } else if let Some(raw) = mgr.state.sections.get(LEARNING_SECTION).cloned() {
        let fp = format!("{:x}", Sha256::digest(pattern.trim().to_lowercase().as_bytes()));
        let mut rows: Vec<Value> = serde_json::from_str(&raw).unwrap_or_default();
        rows.retain(|r| r.get("fingerprint").and_then(Value::as_str) != Some(&fp));
        mgr.state.sections.insert(
            LEARNING_SECTION.into(),
            serde_json::to_string(&rows).unwrap_or_else(|_| "[]".into()),
        );
    }
    mgr.save()?;
    Ok(Value::Bool(true))
}

fn import_batch(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let raw = str_arg(args, "json");
    mgr.state.next_id = mgr.state.next_id.saturating_add(1).max(1);
    let id = mgr.state.next_id;
    let batch_id = format!("batch_{id}");
    mgr.state.import_batches.insert(batch_id.clone(), raw);
    mgr.state.import_batches.insert(id.to_string(), mgr.state.import_batches[&batch_id].clone());
    mgr.save()?;
    Ok(json!({ "ok": true, "id": id, "batchId": batch_id }))
}

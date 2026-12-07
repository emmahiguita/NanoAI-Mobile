//! QUÉ HACE: Perfiles de persona, relaciones, memorias y estado de turno del agente personal.
//! CÓMO FUNCIONA: Mantiene claves exactas esperadas por Dart; delega ejemplos a `persona_examples`.
//! POR QUÉ: Da soporte SQLite-equivalente real a `PersonaRepository` en Windows (< 190 líneas).

use serde_json::{json, Value};

use super::{entity_map, i64_arg, now_ms, str_arg, StoreManager, StoreResult};

fn alloc_id(mgr: &mut StoreManager) -> i64 {
    mgr.state.next_id = mgr.state.next_id.saturating_add(1).max(1);
    mgr.state.next_id
}

pub fn handle(method: &str, args: &Value, mgr: &mut StoreManager) -> StoreResult {
    match method {
        "personaUpsert" => {
            let key = str_arg(args, "personaKey");
            if key.is_empty() {
                return Ok(json!(-1));
            }
            let row_id = mgr
                .state
                .personas
                .get(&key)
                .and_then(|v| v.get("id"))
                .and_then(Value::as_i64)
                .unwrap_or_else(|| alloc_id(mgr));
            mgr.state.personas.insert(
                key.clone(),
                json!({
                    "id": row_id,
                    "personaKey": key,
                    "displayName": str_arg(args, "displayName"),
                    "factsJson": str_arg(args, "factsJson"),
                    "updatedAtMs": now_ms(),
                }),
            );
            mgr.save()?;
            Ok(json!(row_id))
        }
        "personaList" => Ok(Value::Array(mgr.state.personas.values().cloned().collect())),
        "relationshipUpsert" => {
            let key = str_arg(args, "relationshipKey");
            if key.is_empty() {
                return Ok(json!(-1));
            }
            let row_id = mgr
                .state
                .relationships
                .get(&key)
                .and_then(|v| v.get("id"))
                .and_then(Value::as_i64)
                .unwrap_or_else(|| alloc_id(mgr));
            mgr.state.relationships.insert(
                key.clone(),
                json!({
                    "id": row_id,
                    "relationshipKey": key,
                    "displayName": str_arg(args, "displayName"),
                    "factsJson": str_arg(args, "factsJson"),
                    "updatedAtMs": now_ms(),
                }),
            );
            mgr.save()?;
            Ok(json!(row_id))
        }
        "relationshipList" => Ok(Value::Array(mgr.state.relationships.values().cloned().collect())),
        "relationshipDelete" => {
            let key = str_arg(args, "relationshipKey");
            let removed = mgr.state.relationships.remove(&key).is_some();
            if removed {
                mgr.save()?;
            }
            Ok(Value::Bool(removed))
        }
        "relationshipBindScope" => bind_relationship_scope(args, mgr),
        "personalMemorySave" | "personalMemoryUpsert" => save_memory(args, mgr),
        "personalMemoryList" => Ok(Value::Array(list_memories(args, mgr))),
        "personalMemoryDelete" => {
            let id_key = i64_arg(args, "id", -1).to_string();
            let removed = mgr.state.memories.remove(&id_key).is_some();
            if removed {
                mgr.save()?;
            }
            Ok(Value::Bool(removed))
        }
        "personalTurnStateGet" => {
            let scope = str_arg(args, "scopeKey");
            Ok(mgr.state.turn_states.get(&scope).cloned().unwrap_or(Value::Null))
        }
        "personalTurnStateUpsert" | "personalTurnStatePut" => upsert_turn_state(args, mgr),
        other => Err(("UNIMPLEMENTED".into(), format!("Método persona no soportado: {other}"))),
    }
}

fn bind_relationship_scope(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let old_key = str_arg(args, "oldKey");
    let new_key = str_arg(args, "newKey");
    if new_key.is_empty() {
        return Ok(Value::Bool(false));
    }
    if let Some(mut rel) = mgr.state.relationships.remove(&old_key) {
        if let Some(obj) = rel.as_object_mut() {
            obj.insert("relationshipKey".into(), Value::String(new_key.clone()));
            obj.insert("conversationId".into(), Value::String(str_arg(args, "conversationId")));
            obj.insert("updatedAtMs".into(), json!(now_ms()));
        }
        mgr.state.relationships.insert(new_key, rel);
        mgr.save()?;
    }
    Ok(Value::Bool(true))
}

fn save_memory(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let raw = str_arg(args, "json");
    let mut mem: serde_json::Map<String, Value> = if !raw.is_empty() {
        serde_json::from_str(&raw).unwrap_or_default()
    } else {
        entity_map(args, "memory")
    };
    let prev_id = mem.get("id").and_then(Value::as_i64).unwrap_or(-1);
    let id = if prev_id > 0 { prev_id } else { alloc_id(mgr) };
    mem.insert("id".into(), json!(id));
    mgr.state.memories.insert(id.to_string(), Value::Object(mem));
    mgr.save()?;
    Ok(json!(id))
}

fn list_memories(args: &Value, mgr: &StoreManager) -> Vec<Value> {
    let scope = str_arg(args, "scopeKey");
    let offset = i64_arg(args, "offset", 0).max(0) as usize;
    let limit = i64_arg(args, "limit", 100).clamp(1, 500) as usize;
    mgr.state
        .memories
        .values()
        .filter(|m| scope.is_empty() || m.get("scopeKey").and_then(Value::as_str) == Some(&scope))
        .skip(offset)
        .take(limit)
        .cloned()
        .collect()
}

fn upsert_turn_state(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let scope = str_arg(args, "scopeKey");
    if scope.is_empty() {
        return Ok(json!(-1));
    }
    let id = mgr
        .state
        .turn_states
        .get(&scope)
        .and_then(|v| v.get("id"))
        .and_then(Value::as_i64)
        .unwrap_or_else(|| alloc_id(mgr));
    mgr.state.turn_states.insert(
        scope.clone(),
        json!({
            "id": id,
            "scopeKey": scope,
            "key": "personalTurnState",
            "value": str_arg(args, "value"),
            "kind": "personalTurnState",
            "observedAt": i64_arg(args, "observedAt", now_ms()),
            "metadata": {},
        }),
    );
    mgr.save()?;
    Ok(json!(id))
}

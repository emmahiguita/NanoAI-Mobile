//! QUÉ HACE: Almacén de conversaciones, mensajes canónicos, historial web y cursores MCP.
//! CÓMO FUNCIONA: Mantiene particiones por scopeId/convId con límites y orden cronológico.
//! POR QUÉ: Da respaldo real a chat, historial web y sincronización incremental en escritorio.

use serde_json::{json, Value};

use super::{entity_map, history, i64_arg, now_ms, str_arg, StoreManager, StoreResult};

const MAX_MSGS_PER_SCOPE: usize = 400;

pub fn handle(method: &str, args: &Value, mgr: &mut StoreManager) -> StoreResult {
    match method {
        "conversationAssignmentList" => {
            Ok(Value::Array(mgr.state.conv_assignments.values().cloned().collect()))
        }
        "conversationAssign" => {
            let scope = str_arg(args, "scopeId");
            if scope.is_empty() {
                return Ok(Value::Bool(false));
            }
            mgr.state.conv_assignments.insert(scope, args.clone());
            mgr.save()?;
            Ok(Value::Bool(true))
        }
        "conversationMessageAppend" => {
            let scope = str_arg(args, "scopeId");
            if scope.is_empty() {
                return Ok(Value::Bool(false));
            }
            let list = mgr.state.conv_messages.entry(scope).or_default();
            let ev_id = str_arg(args, "eventId");
            if ev_id.is_empty()
                || !list.iter().any(|m| m.get("eventId").and_then(Value::as_str) == Some(&ev_id))
            {
                list.push(args.clone());
                if list.len() > MAX_MSGS_PER_SCOPE {
                    let drop_n = list.len() - MAX_MSGS_PER_SCOPE;
                    list.drain(..drop_n);
                }
                mgr.save()?;
            }
            Ok(Value::Bool(true))
        }
        "conversationStatePut" => {
            let scope = str_arg(args, "scopeId");
            if scope.is_empty() {
                return Ok(Value::Bool(false));
            }
            mgr.state.conv_states.insert(scope, args.clone());
            mgr.save()?;
            Ok(Value::Bool(true))
        }
        "conversationMessageList" => {
            let scope = str_arg(args, "scopeId");
            let limit = i64_arg(args, "limit", 200).clamp(1, 500) as usize;
            let list = mgr.state.conv_messages.get(&scope).cloned().unwrap_or_default();
            let start = list.len().saturating_sub(limit);
            Ok(Value::Array(list[start..].to_vec()))
        }
        "conversationClear" => {
            let scope = str_arg(args, "scopeId");
            if scope.is_empty() {
                return Ok(Value::Bool(false));
            }
            mgr.state.conv_assignments.remove(&scope);
            mgr.state.conv_messages.remove(&scope);
            mgr.state.conv_states.remove(&scope);
            mgr.state.canonical_messages.remove(&scope);
            mgr.state.coverage.remove(&scope);
            let mem_json = str_arg(args, "memoryJson");
            if !mem_json.is_empty() {
                mgr.state.sections.insert("conversation_memory".into(), mem_json);
            }
            mgr.save()?;
            Ok(Value::Bool(true))
        }
        "canonicalMessageUpsert" => upsert_canonical(args, mgr),
        "canonicalMessageList" => Ok(Value::Array(list_canonical(args, mgr))),
        "conversationCoverageRecord" => {
            let scope = str_arg(args, "scopeId");
            if !scope.is_empty() {
                mgr.state.coverage.insert(scope, args.clone());
                mgr.save()?;
            }
            Ok(Value::Bool(true))
        }
        "conversationCoverageList" => Ok(Value::Array(mgr.state.coverage.values().cloned().collect())),
        "syncCursorGet" => {
            let key = ["key", "cursorKey", "scopeId", "channelAccountId"]
                .iter()
                .map(|k| str_arg(args, k))
                .find(|s| !s.is_empty())
                .unwrap_or_else(|| "default".into());
            Ok(mgr.state.sync_cursors.get(&key).cloned().unwrap_or(Value::Null))
        }
        "mcpDeltaBatchApply" => apply_delta_batch(args, mgr),
        "pendingConversationsList" => Ok(Value::Array(
            mgr.state
                .conv_states
                .values()
                .filter(|v| v.get("pending").and_then(Value::as_bool).unwrap_or(false))
                .cloned()
                .collect(),
        )),
        other => history::handle(other, args, mgr),
    }
}

fn upsert_canonical(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let mut item = entity_map(args, "message");
    let scope = item
        .get("scopeId")
        .or_else(|| item.get("conversationId"))
        .and_then(Value::as_str)
        .unwrap_or("default")
        .to_string();
    let msg_id = item
        .get("id")
        .or_else(|| item.get("externalId"))
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    item.entry("atMs").or_insert_with(|| json!(now_ms()));
    let list = mgr.state.canonical_messages.entry(scope).or_default();
    if !msg_id.is_empty() {
        if let Some(pos) = list.iter().position(|m| {
            m.get("id").and_then(Value::as_str) == Some(&msg_id)
                || m.get("externalId").and_then(Value::as_str) == Some(&msg_id)
        }) {
            list[pos] = Value::Object(item);
            mgr.save()?;
            return Ok(Value::Bool(true));
        }
    }
    list.push(Value::Object(item));
    if list.len() > MAX_MSGS_PER_SCOPE {
        let drop_n = list.len() - MAX_MSGS_PER_SCOPE;
        list.drain(..drop_n);
    }
    mgr.save()?;
    Ok(Value::Bool(true))
}

fn list_canonical(args: &Value, mgr: &StoreManager) -> Vec<Value> {
    let scope = ["scopeId", "conversationId"].iter().map(|k| str_arg(args, k)).find(|s| !s.is_empty()).unwrap_or_default();
    let limit = i64_arg(args, "limit", 100).clamp(1, 500) as usize;
    let before_ms = args.get("beforeMs").and_then(Value::as_i64);
    let mut rows: Vec<Value> = mgr
        .state
        .canonical_messages
        .get(&scope)
        .cloned()
        .unwrap_or_default()
        .into_iter()
        .filter(|m| before_ms.map(|b| m.get("atMs").and_then(Value::as_i64).unwrap_or(0) < b).unwrap_or(true))
        .collect();
    if rows.len() > limit {
        rows = rows.split_off(rows.len() - limit);
    }
    rows
}

fn apply_delta_batch(args: &Value, mgr: &mut StoreManager) -> StoreResult {
    let cursor_key = str_arg(args, "cursorKey");
    if !cursor_key.is_empty() {
        mgr.state.sync_cursors.insert(cursor_key, args.get("cursor").cloned().unwrap_or_else(|| args.clone()));
    }
    if let Some(items) = args.get("messages").and_then(Value::as_array) {
        for msg in items {
            let _ = upsert_canonical(msg, mgr);
        }
    }
    mgr.save()?;
    Ok(Value::Bool(true))
}

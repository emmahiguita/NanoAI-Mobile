//! QUÉ HACE: Planificación durable y recuperación de ocurrencias tras reinicios.
//! CÓMO FUNCIONA: Almacena ocurrencias por ID bajo Mutex con transición atómica de claim.
//! POR QUÉ: Evita ejecuciones duplicadas de reglas programadas en NanoAI Desktop.

use serde_json::{json, Value};

use super::{i64_arg, now_ms, str_arg, StoreManager, StoreResult};

pub fn handle(method: &str, args: &Value, mgr: &mut StoreManager) -> StoreResult {
    match method {
        "occurrenceUpsert" => {
            let rule_id = str_arg(args, "ruleId");
            let occ_id = str_arg(args, "occurrenceId");
            let scheduled_at = i64_arg(args, "scheduledAtMs", now_ms());
            if occ_id.is_empty() {
                return Ok(Value::Bool(false));
            }
            mgr.state.occurrences.insert(
                occ_id.clone(),
                json!({
                    "occurrenceId": occ_id,
                    "ruleId": rule_id,
                    "scheduledAtMs": scheduled_at,
                    "status": "scheduled",
                    "updatedAtMs": now_ms(),
                }),
            );
            mgr.save()?;
            Ok(Value::Bool(true))
        }
        "occurrenceClaim" => {
            let occ_id = str_arg(args, "occurrenceId");
            let Some(Value::Object(obj)) = mgr.state.occurrences.get_mut(&occ_id) else {
                return Ok(Value::Bool(false));
            };
            let status = obj.get("status").and_then(Value::as_str).unwrap_or("");
            if status != "scheduled" && status != "recovered" {
                return Ok(Value::Bool(false));
            }
            obj.insert("status".into(), Value::String("claimed".into()));
            obj.insert("updatedAtMs".into(), json!(now_ms()));
            mgr.save()?;
            Ok(Value::Bool(true))
        }
        "occurrenceUpdateStatus" => {
            let occ_id = str_arg(args, "occurrenceId");
            let status = str_arg(args, "status");
            let reason = args.get("reason").and_then(Value::as_str);
            let Some(Value::Object(obj)) = mgr.state.occurrences.get_mut(&occ_id) else {
                return Ok(Value::Bool(false));
            };
            obj.insert("status".into(), Value::String(status));
            obj.insert("updatedAtMs".into(), json!(now_ms()));
            if let Some(r) = reason {
                obj.insert("reason".into(), Value::String(r.to_string()));
            }
            mgr.save()?;
            Ok(Value::Bool(true))
        }
        "occurrenceRecover" => {
            let mut recovered = Vec::new();
            let now = now_ms();
            for obj in mgr.state.occurrences.values_mut() {
                if let Some(map) = obj.as_object_mut() {
                    let status = map.get("status").and_then(Value::as_str).unwrap_or("");
                    if status == "scheduled" || status == "claimed" || status == "recovered" {
                        map.insert("status".into(), Value::String("recovered".into()));
                        map.insert("updatedAtMs".into(), json!(now));
                        recovered.push(Value::Object(map.clone()));
                    }
                }
            }
            if !recovered.is_empty() {
                mgr.save()?;
            }
            Ok(Value::Array(recovered))
        }
        other => Err(("UNIMPLEMENTED".into(), format!("Método occurrence desconocido: {other}"))),
    }
}

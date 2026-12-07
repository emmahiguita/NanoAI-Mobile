//! QUÉ HACE: Despachador de voz, grabación, reproducción MCI y acciones de sistema.
//! CÓMO FUNCIONA: Enruta llamadas `com.nanoai/speech` hacia SAPI COM, waveIn, MCI o GDI/Win32.
//! POR QUÉ: Desacopla cada capacidad en submódulos Win32 reales sin stubs ni bucles zombis.

pub mod capture;
pub mod player;
pub mod tts;
pub mod wav_recorder;
pub mod wavein_ffi;

use serde_json::{json, Value};

use crate::system;

fn arg_str(args: &Value, key: &str) -> String {
    args.get(key).and_then(Value::as_str).unwrap_or("").to_string()
}

fn arg_f64(args: &Value, key: &str, default: f64) -> f64 {
    args.get(key).and_then(Value::as_f64).unwrap_or(default)
}

fn arg_i64(args: &Value, key: &str, default: i64) -> i64 {
    args.get(key).and_then(Value::as_i64).unwrap_or(default)
}

/// Despacha las operaciones compatibles con `com.nanoai/speech` en escritorio Windows.
pub fn dispatch(method: &str, args: Value) -> Result<Value, (String, String)> {
    match method {
        "speak" => Ok(Value::Bool(tts::speak(
            &arg_str(&args, "text"),
            arg_f64(&args, "rate", 1.0),
            false,
        ))),
        "speakAndWait" => Ok(Value::Bool(tts::speak(
            &arg_str(&args, "text"),
            arg_f64(&args, "rate", 1.0),
            true,
        ))),
        "stopSpeaking" => Ok(Value::Bool(tts::stop())),
        "isSpeaking" => Ok(Value::Bool(tts::is_speaking())),
        "setVoiceSessionActive" => Ok(Value::Bool(true)),
        "startListening" => Ok(Value::Bool(capture::start_listening())),
        "consumeUntranscribedPcm" => Ok(json!(capture::consume_pcm_b64())),
        "finishListening" => Ok(Value::Bool(capture::stop_listening())),
        "captureUtterancePcm" => {
            let silence_ms = arg_i64(&args, "silenceMs", 1200).clamp(300, 10_000) as u64;
            let max_ms = arg_i64(&args, "maxDurationMs", 12_000).clamp(1_000, 60_000) as u64;
            Ok(json!(capture::capture_utterance_b64(silence_ms, max_ms)))
        }
        "stop" => {
            let s = capture::stop_listening();
            let t = tts::stop();
            Ok(Value::Bool(s || t))
        }
        "cancel" => {
            capture::cancel();
            tts::stop();
            Ok(Value::Bool(true))
        }
        "startRecordingAudio" => {
            let out_path = arg_str(&args, "outputPath");
            let actual = if out_path.trim().is_empty() {
                std::env::temp_dir().join("nano_voice_note.wav").to_string_lossy().into_owned()
            } else {
                out_path
            };
            Ok(if capture::start_recording_wav(&actual) { Value::String(actual) } else { Value::Null })
        }
        "stopRecordingAudio" => {
            let res = capture::stop_recording_wav();
            Ok(res.get("path").cloned().unwrap_or(Value::Null))
        }
        "cancelRecordingAudio" => Ok(Value::Bool(capture::cancel_recording_wav())),
        "playAudioFile" => {
            let speed = arg_f64(&args, "speed", 1.0);
            if (speed - 1.0).abs() > 0.01 {
                let _ = player::set_speed(speed);
            }
            let pos = args.get("positionMs").and_then(Value::as_i64).filter(|&p| p >= 0);
            Ok(Value::Bool(player::play(
                &arg_str(&args, "path"),
                &arg_str(&args, "ownerId"),
                pos,
            )))
        }
        "pauseAudioFile" => Ok(Value::Bool(player::pause())),
        "stopAudioFile" => Ok(Value::Bool(player::stop(&arg_str(&args, "ownerId")))),
        "seekAudioFile" => Ok(Value::Bool(player::seek(arg_i64(&args, "positionMs", 0)))),
        "setAudioSpeed" => Ok(Value::Bool(player::set_speed(arg_f64(&args, "speed", 1.0)))),
        "getAudioStatus" => Ok(player::status()),
        "getAudioDuration" => Ok(json!(player::duration_ms(&arg_str(&args, "path")))),
        "convertAudioToWav" => Ok(player::convert_to_wav(
            &arg_str(&args, "inputPath"),
            &arg_str(&args, "outputPath"),
        )),
        "mediaControl" => Ok(Value::Bool(system::media_control(&arg_str(&args, "action")))),
        "volumeControl" => {
            let action = arg_str(&args, "action");
            let ok = system::volume_control(&action);
            Ok(json!({ "ok": ok, "action": action }))
        }
        "getBatteryStatus" => Ok(system::battery_status()),
        "getNetworkTransport" => Ok(Value::String(system::network_transport())),
        "setTorch" | "setTimer" | "setAlarm" | "dialNumber" | "launchAndroidPackage" => {
            Ok(Value::Bool(false))
        }
        other => Err(("UNIMPLEMENTED".into(), format!("Método speech no soportado: {other}"))),
    }
}

/// Cierra de forma determinista COM SAPI, captura waveIn y reproductor MCI.
pub fn shutdown() {
    capture::cancel();
    player::stop("");
    tts::shutdown();
}

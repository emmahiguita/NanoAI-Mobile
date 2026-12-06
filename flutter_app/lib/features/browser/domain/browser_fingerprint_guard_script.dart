import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Generador de defensas anti-fingerprinting con farbling coherente por origen.
///
/// QUÉ HACE:
/// - Deriva una semilla determinista `HMAC-SHA256(profileSecret, topLevelOrigin)` por sesión/perfil.
/// - Inyecta protección coherente sobre Canvas, WebGL, AudioContext, Navigator, hardwareConcurrency,
///   deviceMemory, mediaDevices y métricas de pantalla (en modo Estricto).
/// - Enmascara `Function.prototype.toString` para evitar detección trivial de prototipos envueltos.
///
/// CÓMO SE CONECTA:
/// - Inyectado en `AT_DOCUMENT_START` por `BrowserShieldUserScripts`.
/// - Los perfiles `private-*` reciben un secreto efímero nuevo en memoria para no correlacionar sesiones.
abstract final class BrowserFingerprintGuardScript {
  static const String scriptGroup = 'nano_fingerprint_guard';
  static final Map<String, List<int>> _profileSecrets = {};
  static final Random _secureRandom = Random.secure();

  /// Deriva el secreto criptográfico por perfil (efímero por instancia de perfil).
  static List<int> _secretForProfile(String profileId) => _profileSecrets.putIfAbsent(
    profileId,
    () => List<int>.generate(32, (_) => _secureRandom.nextInt(256)),
  );

  /// Libera el secreto en memoria al destruir un perfil privado.
  static void discardProfileSecret(String profileId) => _profileSecrets.remove(profileId);

  /// Calcula semilla entera de 32 bits `HMAC-SHA256(profileSecret, profileId)`.
  static int deriveProfileSeed(String profileId) {
    final b = Hmac(sha256, _secretForProfile(profileId)).convert(utf8.encode('nano-fp:$profileId')).bytes;
    return ((b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3]) & 0x7fffffff;
  }

  /// Construye el script `NanoFingerprintGuard` con farbling determinista por origen.
  static String build({required String profileId, required bool strictMode}) {
    final baseSeed = deriveProfileSeed(profileId);
    return '''
(function() {
  if (window.__nanoFpGuardActive) return;
  window.__nanoFpGuardActive = true;
  const BASE_SEED = $baseSeed >>> 0;
  const STRICT = ${strictMode ? 'true' : 'false'};
  const rawHost = (location.hostname || '').toLowerCase();
  const host = rawHost || (() => { try { return (window.top?.location?.hostname || '').toLowerCase(); } catch (_) { return ''; } })();
  const isMediaAuthSite =
    host === 'youtube.com' || host.endsWith('.youtube.com') ||
    host === 'youtu.be' || host.endsWith('.youtube-nocookie.com') ||
    host === 'google.com' || host.endsWith('.google.com') ||
    host === 'jnn-pa.googleapis.com';
  // Señales de privacidad seguras (no interfieren con BotGuard/WebPO).
  try {
    Object.defineProperty(navigator, 'globalPrivacyControl', { value: true, configurable: false });
    Object.defineProperty(navigator, 'doNotTrack', { value: '1', configurable: false });
    if (navigator.getBattery) { delete Navigator.prototype.getBattery; }
  } catch (_) {}
  if (isMediaAuthSite && !STRICT) return;

  const originKey = (function() {
    try { return (window.top && window.top.location && window.top.location.origin) || location.origin || 'opaque'; }
    catch (_) { return location.origin || 'opaque'; }
  })();

  // Mezcla determinista FNV-1a + Mulberry32 sobre (BASE_SEED, topLevelOrigin, superficie).
  function hashStr(str, seed) {
    let h = (2166136261 ^ seed) >>> 0;
    for (let i = 0; i < str.length; i++) {
      h ^= str.charCodeAt(i);
      h = Math.imul(h, 16777619) >>> 0;
    }
    return h >>> 0;
  }
  function prng(surface) {
    let a = hashStr(originKey + ':' + surface, BASE_SEED);
    return function() {
      a |= 0; a = (a + 0x6D2B79F5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  // Enmascara toString solo en la función envuelta sin alterar Function.prototype.toString global.
  function maskNative(fn, name) {
    try {
      const text = 'function ' + name + '() { [native code] }';
      Object.defineProperty(fn, 'toString', { value: () => text, configurable: true });
    } catch (_) {}
    return fn;
  }

  // 1. Canvas farbling determinista (+/- 1 LSB en subconjunto estable).
  try {
    const cRand = prng('canvas');
    const cDelta = cRand() > 0.5 ? 1 : -1;
    const cStride = 17 + Math.floor(cRand() * 19);
    function farbleImageData(imgData) {
      if (!imgData || !imgData.data) return imgData;
      const d = imgData.data;
      for (let i = 0; i < d.length; i += 4 * cStride) {
        if (d[i + 3] > 0) d[i] = Math.max(0, Math.min(255, d[i] + cDelta));
      }
      return imgData;
    }
    const origGetImageData = CanvasRenderingContext2D.prototype.getImageData;
    CanvasRenderingContext2D.prototype.getImageData = maskNative(function getImageData() {
      return farbleImageData(origGetImageData.apply(this, arguments));
    }, 'getImageData');
    const origToDataURL = HTMLCanvasElement.prototype.toDataURL;
    HTMLCanvasElement.prototype.toDataURL = maskNative(function toDataURL() {
      try {
        const ctx = this.getContext('2d');
        if (ctx && this.width > 0 && this.height > 0 && this.width * this.height <= 262144) {
          const img = origGetImageData.call(ctx, 0, 0, Math.min(8, this.width), Math.min(8, this.height));
          farbleImageData(img);
          ctx.putImageData(img, 0, 0);
        }
      } catch (_) {}
      return origToDataURL.apply(this, arguments);
    }, 'toDataURL');
  } catch (_) {}

  // 2. WebGL farbling (parámetros y readPixels).
  try {
    const glRand = prng('webgl');
    const glDelta = glRand() > 0.5 ? 1 : -1;
    const patchGl = (Proto) => {
      if (!Proto) return;
      const origParam = Proto.getParameter;
      Proto.getParameter = maskNative(function getParameter(p) {
        if (STRICT && p === 37445) return 'Nano Graphics';
        if (STRICT && p === 37446) return 'Nano WebGL Renderer';
        return origParam.apply(this, arguments);
      }, 'getParameter');
      const origRead = Proto.readPixels;
      Proto.readPixels = maskNative(function readPixels() {
        const res = origRead.apply(this, arguments);
        const buf = arguments[6];
        if (buf && buf.length > 8 && buf instanceof Uint8Array) {
          buf[0] = Math.max(0, Math.min(255, buf[0] + glDelta));
        }
        return res;
      }, 'readPixels');
    };
    patchGl(window.WebGLRenderingContext && WebGLRenderingContext.prototype);
    patchGl(window.WebGL2RenderingContext && WebGL2RenderingContext.prototype);
  } catch (_) {}

  // 3. AudioContext farbling imperceptible (1e-7 determinista por origen).
  try {
    const aRand = prng('audio');
    const aEps = (aRand() - 0.5) * 1e-7;
    if (window.AudioBuffer && AudioBuffer.prototype.getChannelData) {
      const origChan = AudioBuffer.prototype.getChannelData;
      AudioBuffer.prototype.getChannelData = maskNative(function getChannelData() {
        const data = origChan.apply(this, arguments);
        if (data && data.length > 0 && !data.__nanoFarbled) {
          for (let i = 0; i < data.length; i += 97) data[i] = data[i] + aEps;
          try { Object.defineProperty(data, '__nanoFarbled', { value: true }); } catch (_) {}
        }
        return data;
      }, 'getChannelData');
    }
  } catch (_) {}

  // 4. Navigator, hardware buckets, mediaDevices y métricas de pantalla.
  try {
    const nRand = prng('navigator');
    const cores = nRand() > 0.5 ? 8 : 4;
    const mem = nRand() > 0.5 ? 8 : 4;
    if (STRICT) {
      Object.defineProperty(navigator, 'hardwareConcurrency', { get: () => cores, configurable: true });
      if ('deviceMemory' in navigator) {
        Object.defineProperty(navigator, 'deviceMemory', { get: () => mem, configurable: true });
      }
      if (window.screen) {
        Object.defineProperty(screen, 'colorDepth', { get: () => 24, configurable: true });
        Object.defineProperty(screen, 'pixelDepth', { get: () => 24, configurable: true });
      }
    }
    if (navigator.mediaDevices && navigator.mediaDevices.enumerateDevices) {
      const origEnum = navigator.mediaDevices.enumerateDevices.bind(navigator.mediaDevices);
      navigator.mediaDevices.enumerateDevices = maskNative(function enumerateDevices() {
        return origEnum().then((list) => list.map((d) => ({
          deviceId: STRICT ? '' : d.deviceId,
          groupId: STRICT ? '' : d.groupId,
          kind: d.kind,
          label: '',
          toJSON: () => ({ deviceId: STRICT ? '' : d.deviceId, groupId: STRICT ? '' : d.groupId, kind: d.kind, label: '' })
        })));
      }, 'enumerateDevices');
    }
  } catch (_) {}
})();
''';
  }
}

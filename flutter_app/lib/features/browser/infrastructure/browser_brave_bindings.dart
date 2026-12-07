import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

const _asset =
    'package:nanoai/features/browser/infrastructure/browser_brave_bindings.dart';

@Native<Pointer<Utf8> Function(Pointer<Utf8>, Bool)>(
  symbol: 'nano_adblock_load',
  assetId: _asset,
)
external Pointer<Utf8> _load(Pointer<Utf8> rules, bool webkit);

@Native<
  Int32 Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>)
>(symbol: 'nano_adblock_check', assetId: _asset)
external int _check(
  Pointer<Utf8> url,
  Pointer<Utf8> source,
  Pointer<Utf8> kind,
  Pointer<Utf8> method,
);

@Native<Pointer<Utf8> Function(Pointer<Utf8>)>(
  symbol: 'nano_adblock_cosmetic',
  assetId: _asset,
)
external Pointer<Utf8> _cosmetic(Pointer<Utf8> url);

@Native<Void Function(Pointer<Utf8>)>(
  symbol: 'nano_adblock_free',
  assetId: _asset,
)
external void _free(Pointer<Utf8> value);

/// Frontera FFI de Brave: compila fuera de la UI y libera cada reserva de memoria.
abstract final class BrowserBraveBindings {
  static bool _nativeAvailable = true;

  /// Compila una generación completa antes de publicarla en el motor compartido.
  static Future<List<Map<String, dynamic>>> load(
    String rules, {
    required bool webkit,
  }) async {
    try {
      return await Isolate.run(() {
        final input = rules.toNativeUtf8();
        try {
          final output = _load(input, webkit);
          if (output == nullptr) throw StateError('Brave rechazó los filtros.');
          try {
            return (jsonDecode(output.toDartString()) as List)
                .map((r) => Map<String, dynamic>.from(r as Map))
                .toList();
          } finally {
            _free(output);
          }
        } finally {
          calloc.free(input);
        }
      });
    } catch (_) {
      _nativeAvailable = false;
      rethrow;
    }
  }

  /// Consulta sin red; null indica que el motor no está disponible.
  static bool? blocks(String url, String source, String kind, String method) {
    if (!_nativeAvailable) return null;
    final urlPtr = url.toNativeUtf8();
    final sourcePtr = source.toNativeUtf8();
    final kindPtr = kind.toNativeUtf8();
    final methodPtr = method.toNativeUtf8();
    try {
      final result = _check(urlPtr, sourcePtr, kindPtr, methodPtr);
      return result < 0 ? null : result == 1;
    } catch (_) {
      _nativeAvailable = false;
      return null;
    } finally {
      calloc.free(urlPtr);
      calloc.free(sourcePtr);
      calloc.free(kindPtr);
      calloc.free(methodPtr);
    }
  }

  /// Devuelve selectores CSS y scriptlets de EasyList específicos para [url].
  static ({List<String> selectors, String script})? cosmeticForUrl(String url) {
    if (!_nativeAvailable) return null;
    final urlPtr = url.toNativeUtf8();
    try {
      final out = _cosmetic(urlPtr);
      if (out == nullptr) return null;
      try {
        final raw = jsonDecode(out.toDartString());
        if (raw is! Map) return null;
        final selectors = (raw['selectors'] as List? ?? const [])
            .whereType<String>()
            .toList();
        final procedural = (raw['procedural'] as List? ?? const [])
            .whereType<String>()
            .toList();
        final baseScript = raw['script'] as String? ?? '';
        final script = procedural.isEmpty
            ? baseScript
            : '$baseScript\n${_buildProceduralRunner(procedural)}';
        if (selectors.isEmpty && script.isEmpty) return null;
        return (selectors: selectors, script: script);
      } finally {
        _free(out);
      }
    } catch (_) {
      return null;
    } finally {
      calloc.free(urlPtr);
    }
  }

  /// Ejecuta reglas cosméticas procedurales de `adblock-rust` (`has-text`, `style`, `remove`).
  static String _buildProceduralRunner(List<String> rules) => '''
(function(){
  const rules=${jsonEncode(rules)}.map(r=>{try{return JSON.parse(r);}catch(_){return null;}}).filter(Boolean);
  if(!rules.length)return;
  const run=()=>{
    for(const r of rules){
      const steps=r.selector||[]; if(!steps.length||steps[0].type!=='css-selector')continue;
      let els=[]; try{els=Array.from(document.querySelectorAll(steps[0].arg));}catch(_){continue;}
      for(let i=1;i<steps.length;i++){
        const st=steps[i];
        if(st.type==='has-text'){const rx=new RegExp(st.arg,'i');els=els.filter(e=>rx.test(e.textContent||''));}
        else if(st.type==='upward'){const n=parseInt(st.arg,10);els=els.map(e=>{if(!Number.isNaN(n)){let p=e;for(let k=0;k<n&&p;k++)p=p.parentElement;return p;}return e.closest?e.closest(st.arg):null;}).filter(Boolean);}
      }
      const act=r.action;
      for(const el of els){
        if(!act||act.type==='remove'){el.style.setProperty('display','none','important');el.setAttribute('hidden','');}
        else if(act.type==='style'&&act.arg){el.style.cssText+=';'+act.arg;}
      }
    }
  };
  let t=null;const obs=new MutationObserver(()=>{if(!t)t=setTimeout(()=>{t=null;run();},220);});
  if(document.body){run();obs.observe(document.body,{childList:true,subtree:true});}
  else document.addEventListener('DOMContentLoaded',()=>{run();if(document.body)obs.observe(document.body,{childList:true,subtree:true});},{once:true});
  window.addEventListener('pagehide',()=>obs.disconnect(),{once:true});
})();
''';
}

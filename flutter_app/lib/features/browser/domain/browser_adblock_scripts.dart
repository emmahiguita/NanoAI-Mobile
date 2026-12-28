// QUÉ: Orquestador de scripts JS de privacidad y bloqueo de anuncios para Nano Browser.
// CÓMO: buildShieldScript = anti-rastreo, sendBeacon blocker, anti-fingerprinting y
//       ocultación cosmética vía adoptedStyleSheets (una sola vez por documento).
//       buildYouTubeAdSkipperScript = delega a BrowserAdblockYtSkipper (archivo separado).
// POR QUÉ: La cosmética antes la aplicaba el plugin con `innerHTML` en cada subrecurso
//          (rechazado por Trusted Types y costoso). adoptedStyleSheets no usa innerHTML.
import 'dart:convert';

import 'browser_adblock_catalog.dart';
import 'browser_adblock_yt_skipper.dart';

abstract final class BrowserAdblockScripts {
  /// Anti-rastreo + anti-fingerprinting + cosmética, inyectado AT_DOCUMENT_START.
  static String buildShieldScript({
    required bool antiFingerprinting,
    bool dataSaver = false,
  }) =>
      '''
(function() {
  if (window.__nanoShieldActive) return;
  window.__nanoShieldActive = true;
  // Cosmética universal resiliente: adoptedStyleSheets con respaldo `<style>` y aislamiento por selector.
  try {
    const css = ${jsonEncode('${BrowserAdblockCatalog.cosmeticSelectors}{display:none!important}')};
    const injectFallback = () => {
      try {
        if (document.getElementById('__nano_cosmetic_base')) return;
        const st = document.createElement('style');
        st.id = '__nano_cosmetic_base';
        st.textContent = css;
        (document.head || document.documentElement)?.appendChild(st);
      } catch (_) {}
    };
    let applied = false;
    try {
      const sh = new CSSStyleSheet();
      sh.replaceSync(css);
      document.adoptedStyleSheets = [...(document.adoptedStyleSheets || []), sh];
      applied = true;
    } catch (_) {}
    if (!applied) {
      if (document.head || document.documentElement) injectFallback();
      else document.addEventListener('DOMContentLoaded', injectFallback, { once: true });
    }
  } catch (_) {}
  const blockedHosts = [
    'doubleclick.net','googlesyndication.com','googleadservices.com',
    'google-analytics.com','googletagmanager.com','taboola.com',
    'outbrain.com','criteo.com','hotjar.com','clarity.ms',
    'scorecardresearch.com','adnxs.com','adsrvr.org'
  ];
  function isTracker(url) {
    try {
      const u = new URL(url, location.href);
      return blockedHosts.some(d => u.hostname === d || u.hostname.endsWith('.' + d));
    } catch (_) { return false; }
  }
  function notifyBlocked(n) {
    try {
      if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler)
        window.flutter_inappwebview.callHandler('nanoShieldBlocked', n || 1);
    } catch (_) {}
  }
  if (navigator.sendBeacon) {
    const origBeacon = navigator.sendBeacon.bind(navigator);
    navigator.sendBeacon = function(url, data) {
      if (isTracker(url)) { notifyBlocked(1); return true; }
      return origBeacon(url, data);
    };
  }
  ${antiFingerprinting ? '''
  try {
    Object.defineProperty(navigator, 'globalPrivacyControl', { value: true, configurable: false });
    Object.defineProperty(navigator, 'doNotTrack', { value: '1', configurable: false });
    if (navigator.getBattery) { delete Navigator.prototype.getBattery; }
  } catch (_) {}
  ''' : ''}
})();
''';

  /// Delega audio y salto al controlador YouTube, separado del bloqueo de red.
  static String buildYouTubeAdSkipperScript({
    bool dataSaver = false,
    bool rewritePlayerData = true,
  }) => BrowserAdblockYtSkipper.buildScript(
    dataSaver: dataSaver,
    rewritePlayerData: rewritePlayerData,
  );

  /// Inyecta reglas cosméticas (`display:none`) y scriptlets de EasyList para el sitio actual.
  static String buildDomainCosmeticScript(
    List<String> selectors,
    String scriptlet,
  ) {
    final chunks = <String>[];
    for (var i = 0; i < selectors.length; i += 80) {
      final end = i + 80 > selectors.length ? selectors.length : i + 80;
      chunks.add('${selectors.sublist(i, end).join(',')}{display:none!important}');
    }
    return '''
(function(){
  var sig=location.href+'|'+${selectors.length};
  if(window.__nanoDomainCosmeticSig===sig)return;
  window.__nanoDomainCosmeticSig=sig;
  try{
    var all=${jsonEncode(selectors)};
    var chunks=${jsonEncode(chunks)};
    var sheets=[];
    for(var i=0;i<chunks.length;i++){
      try{
        var s=new CSSStyleSheet();s.replaceSync(chunks[i]);sheets.push(s);
      }catch(_){
        try{
          var fb=new CSSStyleSheet();
          var start=i*80, end=Math.min(all.length,start+80);
          for(var j=start;j<end;j++){try{fb.insertRule(all[j]+'{display:none!important}');}catch(__){}}
          if(fb.cssRules.length)sheets.push(fb);
        }catch(__){}
      }
    }
    if(sheets.length){
      document.adoptedStyleSheets=[...(document.adoptedStyleSheets||[]),...sheets];
    }else if(chunks.length){
      var st=document.createElement('style');
      st.textContent=chunks.join('\\n');
      (document.head||document.documentElement)?.appendChild(st);
    }
  }catch(_){}
  ${scriptlet.isNotEmpty ? 'try{\n$scriptlet\n}catch(_){}' : ''}
})();
''';
  }
}

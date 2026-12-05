library;

/// Puente JS para pedir barridos SIATA ligeros y aplicar solo texturas nuevas.
abstract final class NanoSiataRadarBridgeJs {
  /// Conserva la deduplicación en Dart y refresca las fuentes MapLibre solo cuando cambia el hash.
  static String build() => '''
function requestNativeSiataRadar(){
  if(window.flutter_inappwebview&&window.flutter_inappwebview.callHandler&&inSiataRadarScope()){
    window.flutter_inappwebview.callHandler('nanoFetchSiataRadar').catch(function(){});
  }
}
window.nanoApplySiataRadarData=function(payload){
  if(!payload||!payload.radar)return;
  siataState=siataState||{};siataState.radar=payload.radar;
  if(wxMode==='radar')loadWxLayer(false);
};
radarPollTimer=setInterval(function(){if(document.hidden||wxMode!=='radar')return;requestNativeSiataRadar();},30000);
''';
}

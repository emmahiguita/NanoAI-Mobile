// nano_siata_injection.dart — Constructor del mapa interactivo (Clima + Explorador de lugares).
// QUÉ HACE: Genera un visor HTML5 + Leaflet con soporte de 4 capas reales (radar, tormentas,
//           nubes satélite IR y anillo AQI/PM2.5) más geocodificación de lugares por búsqueda.
// POR QUÉ: Corrige el mapeo duplicado de capas, elimina publicidad y soporta lugares generales (< 199 líneas).
library;

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Constructor e inyector JS para el visor cartográfico en vivo de Nano.
class NanoSiataInjection {
  const NanoSiataInjection._();

  static String _escapeHtml(String raw) => raw
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  static String _escapeJs(String raw) => raw
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll('\n', ' ')
      .replaceAll('\r', ' ');

  /// Construye el HTML autónomo con Leaflet, RainViewer, Open-Meteo y búsqueda geocodificada.
  static String buildRealWeatherMapHtml({
    required double lat,
    required double lon,
    required bool isDark,
    double? accuracyMeters,
    String areaLabel = 'Ubicación actual',
    String? initialQuery,
    bool weatherMode = true,
  }) {
    final safeArea = _escapeHtml(areaLabel);
    final safeQuery = initialQuery == null ? '' : _escapeJs(initialQuery.trim());
    final acc = (accuracyMeters ?? 35).clamp(10, 2500).round();
    final bg = isDark ? '#0B0F17' : '#F4F5F7';
    final hudBg = isDark ? 'rgba(15,18,24,0.90)' : 'rgba(255,255,255,0.94)';
    final hudText = isDark ? '#F3F4F6' : '#111827';
    final hudSub = isDark ? '#9CA3AF' : '#4B5563';
    final hudBorder = isDark ? 'rgba(255,255,255,0.12)' : 'rgba(0,0,0,0.10)';
    final tileSub = isDark ? 'dark_all' : 'light_all';
    final initMode = weatherMode ? 'radar' : 'place';

    return '''
<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"/>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no"/>
<link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css"/>
<script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
<style>
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent}
html,body,#map{width:100%;height:100%;margin:0;padding:0;background:$bg;font-family:-apple-system,BlinkMacSystemFont,"Inter",sans-serif;overflow:hidden}
.leaflet-control-attribution,.leaflet-control-zoom{display:none!important}
#hud{position:absolute;left:12px;bottom:14px;right:124px;z-index:900;background:$hudBg;color:$hudText;border:1px solid $hudBorder;border-radius:14px;padding:10px 12px;backdrop-filter:blur(12px);font-size:11.5px;line-height:1.4}
#hud-title{font-weight:700;font-size:12.5px;margin-bottom:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#hud-metrics{color:$hudText;font-weight:500}
#hud-sub{color:$hudSub;font-size:10.5px;margin-top:3px}
.user-dot{width:14px;height:14px;border-radius:50%;background:$hudText;border:2.5px solid $bg;box-shadow:0 0 0 4px rgba(128,128,128,0.32)}
</style></head><body>
<div id="map"></div>
<div id="hud">
  <div id="hud-title">$safeArea</div>
  <div id="hud-metrics">Cargando telemetría y capa cartográfica…</div>
  <div id="hud-sub">GPS ${lat.toStringAsFixed(4)}, ${lon.toStringAsFixed(4)} · ±$acc m</div>
</div>
<script>
var curLat=$lat,curLon=$lon,curAcc=$acc,activeMode='$initMode',lastAqi=null,lastPm25=null;
var map=L.map('map',{zoomControl:false,attributionControl:false}).setView([curLat,curLon],13);
window.map=map;
L.tileLayer('https://{s}.basemaps.cartocdn.com/$tileSub/{z}/{x}/{y}{r}.png',{subdomains:'abcd',maxZoom:19}).addTo(map);
var userIcon=L.divIcon({className:'',html:'<div class="user-dot"></div>',iconSize:[14,14],iconAnchor:[7,7]});
var marker=L.marker([curLat,curLon],{icon:userIcon}).addTo(map);
var circle=L.circle([curLat,curLon],{radius:curAcc,color:'$hudSub',weight:1,fillOpacity:0.08}).addTo(map);
var radarLayer=null,satLayer=null,aqiRing=null,radarPath=null,satPath=null;

function aqiColor(v){if(v==null)return'#64748B';if(v<=50)return'#10B981';if(v<=100)return'#F59E0B';if(v<=150)return'#F97316';return'#EF4444';}
function clearOverlays(){
  if(radarLayer){map.removeLayer(radarLayer);radarLayer=null;}
  if(satLayer){map.removeLayer(satLayer);satLayer=null;}
  if(aqiRing){map.removeLayer(aqiRing);aqiRing=null;}
}
function applyOverlay(){
  clearOverlays();
  if(activeMode==='radar'&&radarPath){
    radarLayer=L.tileLayer('https://tilecache.rainviewer.com'+radarPath+'/256/{z}/{x}/{y}/2/1_1.png',{opacity:0.65,maxZoom:19}).addTo(map);
  }else if(activeMode==='rayos'&&radarPath){
    radarLayer=L.tileLayer('https://tilecache.rainviewer.com'+radarPath+'/256/{z}/{x}/{y}/6/1_1.png',{opacity:0.80,maxZoom:19}).addTo(map);
  }else if(activeMode==='nivel'&&satPath){
    satLayer=L.tileLayer('https://tilecache.rainviewer.com'+satPath+'/256/{z}/{x}/{y}/0/0_0.png',{opacity:0.64,maxZoom:19}).addTo(map);
  }else if(activeMode==='calidad_aire'){
    var c=aqiColor(lastAqi);
    aqiRing=L.circle([curLat,curLon],{radius:3200,color:c,weight:2,fillColor:c,fillOpacity:0.24}).addTo(map);
  }
}
function loadRainViewer(){
  fetch('https://api.rainviewer.com/public/weather-maps.json').then(function(r){return r.json();}).then(function(d){
    if(d.radar&&d.radar.past&&d.radar.past.length)radarPath=d.radar.past[d.radar.past.length-1].path;
    if(d.satellite&&d.satellite.infrared&&d.satellite.infrared.length)satPath=d.satellite.infrared[d.satellite.infrared.length-1].path;
    applyOverlay();
  }).catch(function(){});
}
function loadLiveMetrics(lat,lon){
  var wUrl='https://api.open-meteo.com/v1/forecast?latitude='+lat+'&longitude='+lon+'&current=temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,cloud_cover,wind_speed_10m&timezone=auto';
  var aUrl='https://air-quality-api.open-meteo.com/v1/air-quality?latitude='+lat+'&longitude='+lon+'&current=pm2_5,us_aqi';
  Promise.all([fetch(wUrl).then(function(r){return r.json();}),fetch(aUrl).then(function(r){return r.json();}).catch(function(){return null;})]).then(function(res){
    var w=res[0]&&res[0].current?res[0].current:null;
    var a=res[1]&&res[1].current?res[1].current:null;
    if(a){lastAqi=a.us_aqi;lastPm25=a.pm2_5;}
    if(activeMode==='calidad_aire')applyOverlay();
    if(!w)return;
    var parts=[Math.round(w.temperature_2m)+' °C (sensación '+Math.round(w.apparent_temperature)+' °C)','Humedad '+w.relative_humidity_2m+'%','Lluvia '+(w.precipitation||0)+' mm','Nubes '+(w.cloud_cover||0)+'%','Viento '+Math.round(w.wind_speed_10m||0)+' km/h'];
    if(lastPm25!=null)parts.push('PM2.5 '+Math.round(lastPm25)+' µg/m³ (AQI '+(lastAqi||'-')+')');
    document.getElementById('hud-metrics').textContent=parts.join(' · ');
    var t=(w.time||'').split('T');
    document.getElementById('hud-sub').textContent='Coordenadas '+lat.toFixed(4)+', '+lon.toFixed(4)+(t.length>1?' · Actualizado '+t[1]:'')+' · Toca el mapa para consultar';
  }).catch(function(){document.getElementById('hud-metrics').textContent='Sin conexión con telemetría abierta.';});
}
window.nanoSetPosition=function(lat,lon,acc,label){
  curLat=lat;curLon=lon;curAcc=acc||35;
  if(label)document.getElementById('hud-title').textContent=label;
  marker.setLatLng([lat,lon]);circle.setLatLng([lat,lon]).setRadius(curAcc);
  map.setView([lat,lon],13);applyOverlay();loadLiveMetrics(lat,lon);
};
window.nanoSelectLayer=function(id){activeMode=id||'radar';applyOverlay();loadLiveMetrics(curLat,curLon);};
window.nanoSearchPlace=function(q){
  if(!q||!q.trim())return;
  fetch('https://geocoding-api.open-meteo.com/v1/search?name='+encodeURIComponent(q.trim())+'&count=1&language=es&format=json')
    .then(function(r){return r.json();}).then(function(d){
      if(d&&d.results&&d.results.length){
        var p=d.results[0];
        var lbl=[p.name,p.admin1,p.country].filter(Boolean).join(', ');
        window.nanoSetPosition(p.latitude,p.longitude,120,lbl);
      }else{document.getElementById('hud-sub').textContent='No se encontró el lugar: '+q;}
    }).catch(function(){document.getElementById('hud-sub').textContent='Sin conexión para buscar lugares.';});
};
map.on('click',function(e){
  curLat=e.latlng.lat;curLon=e.latlng.lng;marker.setLatLng([curLat,curLon]);
  document.getElementById('hud-title').textContent='Punto seleccionado en el mapa';
  applyOverlay();loadLiveMetrics(curLat,curLon);
});
loadRainViewer();
if('$safeQuery'.length>0){window.nanoSearchPlace('$safeQuery');}else{loadLiveMetrics(curLat,curLon);}
</script></body></html>
''';
  }

  /// Ajusta el tamaño del lienzo Leaflet tras montar o redimensionar el WebView.
  static void inject(InAppWebViewController? controller) {
    controller?.evaluateJavascript(
      source: 'if (window.map && window.map.invalidateSize) { window.map.invalidateSize(); }',
    );
  }
}

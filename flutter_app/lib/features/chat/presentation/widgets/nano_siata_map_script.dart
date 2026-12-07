library;
import 'nano_siata_hud_js.dart';
import 'nano_siata_camera_card_js.dart';
import 'nano_siata_photo_js.dart';
import 'nano_siata_photo_zoom_js.dart';
import 'nano_siata_map_layers_js.dart';
import 'nano_siata_radar_bridge_js.dart';
import 'nano_siata_stations_js.dart';
import 'nano_siata_video_js.dart';
import 'nano_siata_wind_js.dart';
import 'nano_public_camera_layers_js.dart';
/// Genera el `<script>` unificado MapLibre GL JS v5 con mapa base vectorial limpio sin vegetación.
abstract final class NanoSiataMapScript {
  static String build({
    required double lat,
    required double lon,
    required int? acc,
    required bool hasLocationFix,
    required String safeQuery,
    bool isDark = true,
    bool weatherMode = true,
    bool lowRam = false,
  }) {
    final accJs = acc == null ? 'null' : '$acc';
    final hasFixJs = hasLocationFix ? 'true' : 'false';
    final initZoom = hasLocationFix ? 10.6 : 5;
    final initWx = weatherMode ? 'radar' : 'none';
    final scale = lowRam ? 1 : 2;
    final layersJs = NanoSiataMapLayersJs.build();
    final radarBridgeJs = NanoSiataRadarBridgeJs.build();
    final stationsJs = NanoSiataStationsJs.build();
    final windJs = NanoSiataWindJs.build();
    final hudJs = NanoSiataHudJs.build(); final publicCameraJs = NanoPublicCameraLayersJs.build();
    final videoJs = NanoSiataVideoJs.build();
    return '''
if(typeof maplibregl==='undefined'){
  document.getElementById('hud-metrics').textContent='Sin conexión para cargar el motor cartográfico';
  throw new Error('MapLibre unavailable');
}
var curLat=$lat,curLon=$lon,curAcc=$accJs,hasFix=$hasFixJs,isDark=$isDark,lowRam=$lowRam||(navigator.deviceMemory&&navigator.deviceMemory<=2)||(navigator.hardwareConcurrency&&navigator.hardwareConcurrency<=4);
if(lowRam&&document.body)document.body.classList.add('low-ram');
var satErrs=0,usingFallback=false;
var userMarker=null,refreshTimer=null,radarPollTimer=null,metricsAbort=null,cloudMoveTimer=null,nomCache={},lastNomTs=0;
var lastW=null,lastM15=null,lastAir=null;
function buildRealMapStyle(){
  return{
    version:8,
    sources:{
      'gmaps-road':{type:'raster',tiles:['https://mt0.google.com/vt/lyrs=m&hl=es&scale=$scale&x={x}&y={y}&z={z}','https://mt1.google.com/vt/lyrs=m&hl=es&scale=$scale&x={x}&y={y}&z={z}','https://mt2.google.com/vt/lyrs=m&hl=es&scale=$scale&x={x}&y={y}&z={z}','https://mt3.google.com/vt/lyrs=m&hl=es&scale=$scale&x={x}&y={y}&z={z}'],tileSize:256,maxzoom:20},
      'esri-sat':{type:'raster',tiles:['https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'],tileSize:256,maxzoom:18},
      'esri-ref':{type:'raster',tiles:['https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}'],tileSize:256,maxzoom:16},
      'osm-fallback':{type:'raster',tiles:['https://tile.openstreetmap.org/{z}/{x}/{y}.png'],tileSize:256,maxzoom:19}
    },
    layers:[
      {id:'gmaps-road-layer',type:'raster',source:'gmaps-road'},
      {id:'esri-sat-layer',type:'raster',source:'esri-sat',layout:{visibility:'none'}},
      {id:'osm-fallback-layer',type:'raster',source:'osm-fallback',layout:{visibility:'none'}},
      {id:'esri-ref-layer',type:'raster',source:'esri-ref',layout:{visibility:'none'}}
    ]
  };
}
var map=new maplibregl.Map({container:'map',style:buildRealMapStyle(),center:[curLon,curLat],zoom:$initZoom,minZoom:2,maxZoom:18,pixelRatio:lowRam?1:Math.min(window.devicePixelRatio||1,1.5),maxTileCacheSize:lowRam?6:12,maxParallelImageRequests:lowRam?4:8,refreshExpiredTiles:false,preserveDrawingBuffer:false,fadeDuration:lowRam?0:180,dragPan:true,doubleClickZoom:true,touchZoomRotate:true,dragRotate:false,attributionControl:false,pitchWithRotate:false,maxPitch:0,touchPitch:false,bearing:0,pitch:0});
window.map=map;if(map.touchZoomRotate)map.touchZoomRotate.disableRotation();
function syncUserMarker(){
  if(!hasFix)return;
  if(!userMarker){
    var el=document.createElement('div');el.className='user-dot';
    userMarker=new maplibregl.Marker({element:el}).setLngLat([curLon,curLat]).addTo(map);
  }else{userMarker.setLngLat([curLon,curLat]);}
  var ce=document.getElementById('hud-coords');
  if(ce)ce.textContent=fmtCoords(curLat,curLon)+(curAcc!=null?' · ±'+curAcc+' m':'');
}
$windJs
$stationsJs
$layersJs
$hudJs
${NanoSiataPhotoJs.build()}
${NanoSiataPhotoZoomJs.build()}
${NanoSiataCameraCardJs.build()}
$publicCameraJs$videoJs
wxMode='$initWx';if(wxMode!=='none'&&!wxReduced)wxPlaying=true;
function reverseName(lat,lon){
  var key=lat.toFixed(3)+','+lon.toFixed(3);
  if(nomCache[key]){document.getElementById('hud-title').textContent=nomCache[key];return;}
  var now=Date.now();if(now-lastNomTs<1100)return;lastNomTs=now;
  fetch('https://nominatim.openstreetmap.org/reverse?format=json&lat='+lat+'&lon='+lon+'&zoom=14&accept-language=es')
    .then(function(r){if(!r.ok)throw new Error(r.status);return r.json();}).then(function(d){
      if(!d||!d.address)return;var a=d.address;
      var lbl=[a.suburb||a.neighbourhood||a.town||a.village,a.city||a.municipality||a.state].filter(Boolean).slice(0,2).join(', ');
      if(lbl){nomCache[key]=lbl;document.getElementById('hud-title').textContent=lbl;}
    }).catch(function(){});
}
function loadLiveMetrics(lat,lon){
  if(!hasFix){document.getElementById('hud-metrics').textContent='Toca el mapa o activa GPS para consultar clima';return;}
  if(metricsAbort)try{metricsAbort.abort();}catch(_){}
  metricsAbort=typeof AbortController!=='undefined'?new AbortController():null;
  var opt=metricsAbort?{signal:metricsAbort.signal,cache:'no-store'}:{cache:'no-store'};
  var wUrl='https://api.open-meteo.com/v1/forecast?latitude='+lat+'&longitude='+lon+'&current=temperature_2m,apparent_temperature,relative_humidity_2m,precipitation,cloud_cover,weather_code,wind_speed_10m,wind_direction_10m,wind_gusts_10m&hourly=wind_speed_700hPa,wind_direction_700hPa&forecast_hours=1&minutely_15=precipitation,cape,weather_code&forecast_minutely_15=12&timezone=auto';
  var aUrl='https://air-quality-api.open-meteo.com/v1/air-quality?latitude='+lat+'&longitude='+lon+'&current=us_aqi,pm2_5';
  Promise.allSettled([fetch(wUrl,opt).then(function(r){return r.ok?r.json():null;}),fetch(aUrl,opt).then(function(r){return r.ok?r.json():null;})])
    .then(function(res){
      var w=res[0].value&&res[0].value.current?res[0].value.current:null;
      var h=res[0].value&&res[0].value.hourly?res[0].value.hourly:null;
      var m15=res[0].value&&res[0].value.minutely_15?res[0].value.minutely_15:null;
      var aq=res[1].value&&res[1].value.current?res[1].value.current.us_aqi:null;
      lastW=w;lastM15=m15;lastAir=aq;
      var wSpd=(h&&h.wind_speed_700hPa&&h.wind_speed_700hPa[0]!=null)?h.wind_speed_700hPa[0]:(w?w.wind_speed_10m:null);
      var wDir=(h&&h.wind_direction_700hPa&&h.wind_direction_700hPa[0]!=null)?h.wind_direction_700hPa[0]:(w?w.wind_direction_10m:null);
      if(wSpd!=null&&wDir!=null)setWindData(siataState?siataState.estaciones:null,wSpd,wDir);
      renderHud(w,m15,aq);
    }).catch(function(){});
}
function requestNativeSiata(lat,lon){
  if(window.flutter_inappwebview&&window.flutter_inappwebview.callHandler){
    window.flutter_inappwebview.callHandler('nanoFetchSiata',lat,lon).catch(function(){});
  }
}
function handleLayerPill(btn){
  var act=btn.dataset.layer;
  if(act==='radar'||act==='nubes'){
    selectWxMode(act);
    document.querySelectorAll('.wx-pill').forEach(function(b){b.classList.toggle('active',b.dataset.layer===act);});
    document.getElementById('radar-bar').style.display='flex';
    syncSiataVisibility();loadWxLayer(true);return;
  }
  if(act==='viento'){btn.classList.toggle('active');toggleWindLayer(btn.classList.contains('active'));return;}
  if(act==='camaras'){btn.classList.toggle('active');toggleCamerasLayer(btn.classList.contains('active'));}
}
window.nanoApplySiataData=function(payload){
  if(!payload)return;siataState=payload;
  setCameraCatalog(payload.cameras, payload.rainEta && payload.rainEta.camera);
  if(map.getSource('gmaps-road'))ensureSiataSources();
  if(payload.estaciones)setWindData(payload.estaciones,windFallback?windFallback.spd:null,windFallback?windFallback.fromDeg:null);
  renderHud(lastW,lastM15,lastAir);
  if(wxMode==='radar')loadWxLayer(false);
};
window.nanoApplyGlobalCameras=function(cams){
  // Limpia vectores locales al salir del Valle de Aburrá y actualiza el catálogo regional.
  siataState=null;
  if(typeof setWindData==='function')setWindData({type:'FeatureCollection',features:[]},windFallback?windFallback.spd:null,windFallback?windFallback.fromDeg:null);
  setCameraCatalog(cams);
  if(map.getSource('gmaps-road'))syncCameraMarkers(cameraCatalog);
};
window.nanoSelectLayer=function(id){var b=document.querySelector('.lyr-pill[data-layer="'+id+'"]');if(b)handleLayerPill(b);};
window.nanoSetPosition=function(lat,lon,acc,label){
  curLat=lat;curLon=lon;curAcc=(typeof acc==='number'&&acc>0)?acc:null;hasFix=true;
  if(label&&!/^-?\\d/.test(label))document.getElementById('hud-title').textContent=label;else reverseName(lat,lon);
  syncUserMarker();map.flyTo({center:[lon,lat],zoom:10.6,pitch:0,bearing:0,duration:650});
  loadLiveMetrics(lat,lon);requestNativeSiata(lat,lon);
};
window.nanoSearchPlace=function(q){
  var clean=(q||'').trim();if(!clean)return;
  var m=clean.match(/^(-?\\d+(?:\\.\\d+)?)\\s*[,;]\\s*(-?\\d+(?:\\.\\d+)?)\$/);
  if(m&&Math.abs(+m[1])<=90&&Math.abs(+m[2])<=180){window.nanoSetPosition(+m[1],+m[2],null,'');return;}
  fetch('https://geocoding-api.open-meteo.com/v1/search?name='+encodeURIComponent(clean)+'&count=1&language=es&format=json')
    .then(function(r){if(!r.ok)throw new Error(r.status);return r.json();}).then(function(d){
      if(d&&d.results&&d.results.length){var p=d.results[0];window.nanoSetPosition(p.latitude,p.longitude,null,[p.name,p.admin1,p.country].filter(Boolean).join(', '));}
      else{document.getElementById('hud-sub').textContent='No se encontró: '+clean;}
    }).catch(function(){document.getElementById('hud-sub').textContent='Sin conexión para buscar.';});
};
window.nanoRefresh=function(){if(hasFix)loadLiveMetrics(curLat,curLon);loadWxLayer(true);requestNativeSiata(curLat,curLon);};
// El cierre puede llegar del controlador y de pagehide; libera el mapa una sola vez.
window.nanoDispose=function(){
  if(!map)return;
  clearWxLayers();stopWind();stopCamRefresh();stopCamVideo();clearCamHist();
  clearTimeout(cloudMoveTimer);clearInterval(refreshTimer);clearInterval(radarPollTimer);
  if(metricsAbort)metricsAbort.abort();
  map.remove();window.map=null;
};
map.on('error',function(e){
  if(e&&e.sourceId==='gmaps-road'){if(++satErrs===4&&!usingFallback){usingFallback=true;map.setLayoutProperty('gmaps-road-layer','visibility','none');map.setLayoutProperty('osm-fallback-layer','visibility','visible');}}
});
map.on('click',function(e){if(['nano-cam-points','nano-fotodeteccion-dots','nano-cali-fotodeteccion-dots'].some(function(id){return map.getLayer(id)&&map.queryRenderedFeatures(e.point,{layers:[id]}).length;}))return;curLat=e.lngLat.lat;curLon=e.lngLat.lng;curAcc=null;hasFix=true;syncUserMarker();reverseName(curLat,curLon);loadLiveMetrics(curLat,curLon);requestNativeSiata(curLat,curLon);});
// Un zoom también inicia movimiento en MapLibre; pausa hasta que termine la cámara.
map.on('movestart',function(){mapBusy=true;windDragging=true;stopWxAnim();stopWindPulse();});
map.on('move',function(){if(windActive)drawRealWindVectors();});
function onViewportSettled(){
  mapBusy=false;windDragging=false;
  if(wxPlaying)startWxAnim(false);
  if(windActive)startWind();
  clearTimeout(cloudMoveTimer);
  if(wxMode==='nubes'&&!(typeof goesCoversViewport==='function'&&goesCoversViewport())){
    // Mantiene las nubes visibles; se reemplazan al montar (no "desaparecen" al acercarse).
    cloudMoveTimer=setTimeout(function(){loadNoaaSat(true);},450);
  }else if(wxMode==='radar'&&typeof syncRadarScope==='function'){
    cloudMoveTimer=setTimeout(syncRadarScope,450);
  }
}
map.on('moveend',onViewportSettled);
map.on('resize',resizeWindCanvas);
document.addEventListener('visibilitychange',function(){if(document.hidden){stopWxAnim();stopWind();}else{if(wxPlaying)startWxAnim(false);if(windActive)startWind();}});
window.addEventListener('pagehide',window.nanoDispose);
bindHudControls();bindVideoHub();
map.once('load',function(){initWindCanvas();ensureSiataSources();syncUserMarker();document.getElementById('radar-bar').style.display=wxMode==='none'?'none':'flex';loadWxLayer(true);if(hasFix)reverseName(curLat,curLon);if('$safeQuery'.length>0)window.nanoSearchPlace('$safeQuery');else loadLiveMetrics(curLat,curLon);});
refreshTimer=setInterval(function(){if(document.hidden)return;if(hasFix)loadLiveMetrics(curLat,curLon);loadWxLayer(false);requestNativeSiata(curLat,curLon);},120000);
$radarBridgeJs
''';
  }
}

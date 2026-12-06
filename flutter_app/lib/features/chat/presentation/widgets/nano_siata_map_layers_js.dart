library;

import 'nano_siata_frame_playback_js.dart';
import 'nano_siata_goes_js.dart';

/// Genera el motor JS de animación meteorológica lenta, coordinada y sin parpadeo.
abstract final class NanoSiataMapLayersJs {
  static String build() =>
      '${NanoSiataGoesJs.build()}\n'
      '${NanoSiataFramePlaybackJs.build()}\n'
      r'''
var wxReduced=window.matchMedia&&window.matchMedia('(prefers-reduced-motion: reduce)').matches;
var wxMode='radar',wxWindow='3h',wxPlaying=false;
var wxFrames=[],wxBlobs=[],wxIdx=-1,wxStartTimer=null;
var wxAbort=null,wxSig='',wxSource='',wxVersion=0,mapBusy=false;

function wxLayerId(i){return'wx-lyr-'+i;}
function wxSrcId(i){return'wx-src-'+i;}
function targetOpacity(){return wxMode==='nubes'?0.78:0.8;}
function setWxBar(text,badgeTxt,badgeCls){
  var t=document.getElementById('radar-time');if(t&&text!=null)t.textContent=text;
  var b=document.getElementById('radar-badge');
  if(b&&badgeTxt!=null){b.textContent=badgeTxt;b.className=badgeCls||'badge-live';}
}
function clearWxLayers(){
  wxVersion++;stopWxAnim();wxIdx=-1;wxSig='';
  if(typeof lastGoesBounds!=='undefined')lastGoesBounds=null;
  if(typeof lastGoesZoom!=='undefined')lastGoesZoom=null;
  if(wxAbort)try{wxAbort.abort();}catch(_){}wxAbort=null;
  if(wxBlobs.length){wxBlobs.forEach(function(u){try{URL.revokeObjectURL(u);}catch(_){}});wxBlobs=[];}
  if(!map)return;
  for(var i=0;i<18;i++){
    if(map.getLayer(wxLayerId(i)))map.removeLayer(wxLayerId(i));
    if(map.getSource(wxSrcId(i)))map.removeSource(wxSrcId(i));
  }
  if(map.getLayer('wx-cov-lyr'))map.removeLayer('wx-cov-lyr');
  if(map.getSource('wx-cov-src'))map.removeSource('wx-cov-src');
  wxFrames=[];syncSiataVisibility();
}
// Respeta el orden real del estilo: los rótulos y las estaciones quedan encima.
function wxBeforeId(){
  var layer=map.getStyle().layers.find(function(l){return l.id==='esri-ref-layer'||l.id==='siata-rain-dots'||l.type==='symbol';});
  return layer&&layer.id;
}
function latestObsTime(){
  for(var i=wxFrames.length-1;i>=0;i--){if(!wxFrames[i].nowcast)return wxFrames[i].time;}
  return wxFrames.length?wxFrames[wxFrames.length-1].time:0;
}
function siataFrameEpoch(raw){
  // Interpreta la hora local de SIATA como hora de Colombia antes de comparar frescura.
  var m=/^(\d{4})-(\d{2})-(\d{2})\s+(\d{2}):(\d{2})/.exec(raw||'');
  return m?Date.UTC(+m[1],+m[2]-1,+m[3],+m[4]+5,+m[5])/1000:(Date.parse(raw)||0)/1000;
}
// La capa y el reloj cambian juntos cuando el siguiente cuadro está preparado.
function showWxFrame(nextIdx,animate){
  if(!map||!wxFrames.length)return;
  var previous=wxIdx;
  wxIdx=normalizeWxIndex(nextIdx);
  applyWxOpacity(previous,animate);
  var sc=document.getElementById('radar-scrub');if(sc)sc.value=wxIdx;
  var f=wxFrames[wxIdx],latest=latestObsTime(),cutoff=wxMode==='radar'?30:120;
  var latestAge=latest?Math.max(0,Math.round((Date.now()/1000-latest)/60)):0;
  var frameAge=f.time?Math.max(0,Math.round((Date.now()/1000-f.time)/60)):0;
  var isLiveFrame=(!f.nowcast&&f.time===latest&&f.time<=Date.now()/1000);window.wxHistorical=!isLiveFrame||latestAge>cutoff;
  var badge='HISTÓRICO',cls='badge-hist';
  if(f.nowcast){badge='PRONÓSTICO';cls='badge-fc';}
  else if(latestAge>cutoff){badge='CADUCADO';cls='badge-stale';}
  else if(isLiveFrame){badge=latestAge<=10?'OBSERVADO':'RECIENTE';cls=latestAge<=10?'badge-live':'badge-hist';}
  syncSiataVisibility();
  var lead=Math.ceil((f.time-Date.now()/1000)/60);
  var clock=(f.receipt?'Recibido ':'')+fmtTs(f.time);
  setWxBar(clock+(lead>0?' · en '+lead+'m':' · hace '+frameAge+'m'),badge,cls);
  // El viento disponible es actual: no se mezcla con frames históricos/pronóstico.
  if(typeof syncDataMode==='function')syncDataMode();if(window.wxHistorical&&typeof toggleWindLayer==='function')toggleWindLayer(false);
}
function syncPlayBtn(){var p=document.getElementById('radar-play');if(p)p.textContent=wxPlaying?'||':'▶';}
function mountWxFrames(frames,srcLabel,covUrl){
  if(!map||!frames.length){setWxBar('Sin cuadros disponibles','SIN SEÑAL','badge-stale');return;}
  var nextSig=wxSig;if(wxFrames.length)clearWxLayers();wxSig=nextSig;
  // Adopta los blobs de ESTE lote DESPUÉS de limpiar los anteriores, para no revocarlos
  // antes de usarlos (era la causa de que las nubes desaparecieran al recargar/zoom).
  wxBlobs=frames.map(function(f){return f.imgUrl;}).filter(function(u){return u&&u.indexOf('blob:')===0;});
  if(typeof lowRam!=='undefined'&&lowRam&&frames.length>4)frames=frames.slice(-4);
  wxFrames=frames;wxSource=srcLabel;syncPlayBtn();
  var before=wxBeforeId(),sc=document.getElementById('radar-scrub');
  if(sc){sc.min=0;sc.max=Math.max(0,frames.length-1);sc.value=0;}
  if(covUrl){
    map.addSource('wx-cov-src',{type:'raster',tiles:[covUrl],tileSize:256,maxzoom:8});
    map.addLayer({id:'wx-cov-lyr',type:'raster',source:'wx-cov-src',paint:{'raster-opacity':0.12}},before);
  }
  frames.forEach(function(f,i){
    if(f.imgUrl){map.addSource(wxSrcId(i),{type:'image',url:f.imgUrl,coordinates:f.coords});}
    else{map.addSource(wxSrcId(i),{type:'raster',tiles:[f.tileUrl],tileSize:256,maxzoom:f.maxz||7});}
    var paint={'raster-opacity':0,'raster-opacity-transition':{duration:0},'raster-fade-duration':0,'raster-resampling':'linear'};
    // Nubes: alleen contraste suave para reducir el "barro" sin perder el color.
    if(wxMode==='nubes'){paint['raster-contrast']=0.35;paint['raster-brightness-min']=0.02;}
      map.addLayer({id:wxLayerId(i),type:'raster',source:wxSrcId(i),paint:paint},before);
  });
  if(map.getLayer('nano-cam-points'))map.moveLayer('nano-cam-points');
  syncPlayBtn();
  wxStartTimer=setTimeout(function(){wxStartTimer=null;startWxAnim(true);},180);
}
function windowSec(){return{'1h':3600,'3h':10800,'6h':21600}[wxWindow]||10800;}
function syncBaseMapForMode(){
  if(!map)return;
  var satMode=(wxMode==='nubes');
  if(map.getLayer('esri-sat-layer'))map.setLayoutProperty('esri-sat-layer','visibility',satMode?'visible':'none');
  if(map.getLayer('esri-ref-layer'))map.setLayoutProperty('esri-ref-layer','visibility',satMode?'visible':'none');
  if(map.getLayer('gmaps-road-layer'))map.setLayoutProperty('gmaps-road-layer','visibility',(!satMode&&!usingFallback)?'visible':'none');
  if(map.getLayer('osm-fallback-layer'))map.setLayoutProperty('osm-fallback-layer','visibility',(!satMode&&usingFallback)?'visible':'none');
}
// Caja del radar local ampliada: el GPS suele caer en el borde del valle
// (p. ej. Montebello/Amagá) y antes quedaba fuera, cayendo al mosaico global
// cuadriculado. El radar SIATA cubre este margen.
function nearAburraRadar(){
  var mc=map?map.getCenter():null;
  return !!(mc&&mc.lat>=5.78&&mc.lat<=6.65&&mc.lng>=-75.98&&mc.lng<=-75.02);
}
// Dentro del valle se muestra reflectividad local con sus límites publicados.
function inSiataRadarScope(){
  var mc=map?map.getCenter():null;
  return !!(mc&&map.getZoom()>=7.5&&nearAburraRadar());
}
function syncRadarScope(){
  if(wxMode!=='radar'||!map)return;
  if(inSiataRadarScope()!==(wxSig.indexOf('SIATA|')===0))loadWxLayer(false);
}
function loadWxLayer(force){
  if(!map)return;
  syncBaseMapForMode();
  if(typeof syncSiataVisibility==='function')syncSiataVisibility();
  if(wxMode==='radar'&&inSiataRadarScope()){
    var rd=siataState&&siataState.radar;
    // SIATA nítido siempre que haya >=1 barrido. Sin mosaicos globales (cuadrados).
    if(rd&&rd.isFresh&&rd.frames.length>=1){
      var b=rd.bounds,sig='SIATA|'+rd.lastFrameTime;
      if(!force&&sig===wxSig&&wxFrames.length)return;
      clearWxLayers();wxSig=sig;
      var coords=[[b[0],b[3]],[b[2],b[3]],[b[2],b[1]],[b[0],b[1]]];
      // Conserva el sello temporal de cada imagen oficial para detectar cuadros atrasados.
      var frms=rd.frames.slice(-4).map(function(fr){return{imgUrl:fr.image,coords:coords,time:siataFrameEpoch(fr.time),receipt:rd.timesAreReceipts,nowcast:false};});
      // Nowcast: cuadros intermedios por flujo global entre barridos reales (movimiento continuo).
      if(frms.length>=2&&typeof buildNowcast==='function'){var vv=wxVersion;buildNowcast(frms,function(exp){if(vv!==wxVersion)return;mountWxFrames(exp,'SIATA');});}else{mountWxFrames(frms,'SIATA');}
      return;
    }
    // Aburrá sin SIATA: NO usar mosaicos (cuadrados). Estado limpio.
    clearWxLayers();wxSig='SIATA|WAIT';wxSource='SIATA';
    setWxBar('Esperando barrido SIATA','SIN SEÑAL','badge-stale');return;
  }
  if(wxMode==='nubes'){loadNoaaSat(force);return;}
  loadGlobalRadar(force);
}
function loadGlobalRadar(force){
  if(force){clearWxLayers();setWxBar('Cargando lluvia…','CARGANDO','badge-hist');}
  var ver=wxVersion;if(wxAbort)try{wxAbort.abort();}catch(_){}
  wxAbort=typeof AbortController!=='undefined'?new AbortController():null;
  var opt=wxAbort?{signal:wxAbort.signal,cache:'no-store'}:{cache:'no-store'};
  function apply(d,src,defHost,cs,withCov){
    if(ver!==wxVersion)return false;
    var host=d.host||defHost,cut=Date.now()/1000-windowSec();
    var past=(d.radar&&d.radar.past?d.radar.past:[]).filter(function(f){return f.time>=cut;}).slice(-6);
    if(!past.length&&d.radar&&d.radar.past)past=d.radar.past.slice(-6);
    var next=(d.radar&&d.radar.nowcast?d.radar.nowcast:[]).slice(0,4);
    var all=past.map(function(f){return{path:f.path,time:f.time,nowcast:false};}).concat(next.map(function(f){return{path:f.path,time:f.time,nowcast:true};}));
    if(!all.length)return false;
    var sig=src+'|'+wxWindow+'|'+all.map(function(f){return f.path;}).join('|');
    if(!force&&sig===wxSig&&wxFrames.length)return true;
    clearWxLayers();ver=wxVersion;wxSig=sig;
    // LibreWXR sirve el detalle nativo hasta z12. RainViewer deja de servir mosaicos en z7.
    var maxZoom=withCov?7:12;
    var frms=all.map(function(f){return{tileUrl:host+f.path+'/256/{z}/{x}/{y}/'+cs+'/1_1.png',maxz:maxZoom,time:f.time,nowcast:f.nowcast};});
    var cov=withCov?'https://tilecache.rainviewer.com/v2/coverage/0/256/{z}/{x}/{y}/0/0_0.png':null;
    mountWxFrames(frms,src,cov);return true;
  }
  getLibreWxrManifest(opt)
    .then(function(d){if(!apply(d,'LibreWXR','https://api.librewxr.net',6,false))throw new Error('empty');})
    .catch(function(e){
      if(e&&e.name==='AbortError')return;
      fetch('https://api.rainviewer.com/public/weather-maps.json',opt).then(function(r){if(!r.ok)throw new Error(r.status);return r.json();})
        .then(function(d){if(!apply(d,'RainViewer','https://tilecache.rainviewer.com',2,true))setWxBar('Sin señal de radar','OFFLINE','badge-stale');})
        .catch(function(){if(ver===wxVersion)setWxBar('Radar sin conexión','OFFLINE','badge-stale');});
    });
}
''';
}

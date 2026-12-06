/// Fuentes satelitales del modo Nubes sobre la geometría proyectada del mapa.
library;

/// Genera las funciones JS optimizadas de descarga satelital sobre MapLibre GL JS v5.
abstract final class NanoSiataGoesJs {
  static String build() => r'''
var lastGoesBounds=null,lastGoesZoom=null;
var libreWxrCache=null,libreWxrTs=0,libreWxrInFlight=null;

function getLibreWxrManifest(opt){
  var now=Date.now();
  if(libreWxrCache&&(now-libreWxrTs)<60000)return Promise.resolve(libreWxrCache);
  if(libreWxrInFlight)return libreWxrInFlight;
  libreWxrInFlight=fetch('https://api.librewxr.net/public/weather-maps.json',opt||{cache:'no-store'})
    .then(function(r){if(!r.ok)throw new Error(r.status);return r.json();})
    .then(function(d){libreWxrCache=d;libreWxrTs=Date.now();libreWxrInFlight=null;return d;})
    .catch(function(e){libreWxrInFlight=null;throw e;});
  return libreWxrInFlight;
}
// Los mosaicos IR de LibreWXR solo tienen detalle hasta z6. A zoom urbano se
// perciben como cuadrados enormes, así que ese respaldo queda desactivado.
function libreWxrAllowed(){
  return !map||map.getZoom()<6.5;
}
function goesCoversViewport(){
  // Frames de LibreWXR (sin límites NOAA) dejan de cubrir la vista al acercarse:
  // eso obliga a recargar y pasar a NOAA (nitido) en lugar de dejar cuadrados.
  if(wxFrames.length&&!lastGoesBounds)return libreWxrAllowed();
  if(!lastGoesBounds||!wxFrames.length||!map)return false;
  // Si el usuario se acerca más de un nivel de zoom, la textura satelital actual queda
  // borrosa (se percibe como "las nubes desaparecen"); hay que re-descargar a mayor detalle.
  if(lastGoesZoom!=null&&map.getZoom()-lastGoesZoom>1.0)return false;
  var b=map.getBounds();
  return b.getWest()>=lastGoesBounds.w-0.02&&b.getEast()<=lastGoesBounds.e+0.02&&
         b.getSouth()>=lastGoesBounds.s-0.02&&b.getNorth()<=lastGoesBounds.n+0.02;
}
function to3857(lon,lat){
  var x=lon*20037508.34/180;
  var y=Math.log(Math.tan((90+Math.max(-85,Math.min(85,lat)))*Math.PI/360))*20037508.34/Math.PI;
  return[x,y];
}
// Aplica el presupuesto de cuadros antes de descargar y crear los Blob URL.
function preloadBlobs(frms,opt,ver){
  var selected=lowRam?frms.slice(-4):frms;
  return Promise.all(selected.map(function(f){
    return fetch(f.imgUrl,opt).then(function(r){return r.ok?r.blob():null;}).then(function(blob){
      if(!blob||!blob.size||!blob.type.startsWith('image/')||ver!==wxVersion)return null;
      // NO registramos aquí: mountWxFrames adopta estos blobs DESPUÉS de limpiar los
      // anteriores. Si se registraran antes, clearWxLayers revocaría los recién creados.
      var u=URL.createObjectURL(blob);
      return{imgUrl:u,coords:f.coords,time:f.time,nowcast:f.nowcast};
    }).catch(function(){return null;});
  })).then(function(list){return list.filter(Boolean);});
}
// Los mosaicos globales se ajustan a cualquier encuadre sin conservar límites de NOAA.
function loadLibreWxrSat(opt,ver){
  // Nunca montar mosaicos IR cuadrados en zoom urbano. Si ya hay nubes NOAA se
  // conservan; si lo visible eran cuadrados, se limpian y se deja un estado sobrio.
  if(!libreWxrAllowed()){
    if(!lastGoesBounds)clearWxLayers();
    wxSig='SAT|NOZOOM';
    if(ver===wxVersion)setWxBar('Satélite no disponible a este zoom','SIN SEÑAL','badge-stale');
    return;
  }
  lastGoesBounds=null;
  getLibreWxrManifest(opt).then(function(d){
    if(ver!==wxVersion)return;
    var host=d.host||'https://api.librewxr.net';
    var ir=(d.satellite&&d.satellite.infrared?d.satellite.infrared:[]).slice(-6);
    if(!ir.length){setWxBar('Sin capturas satelitales','OFFLINE','badge-stale');return;}
    var sig='SATIR|'+wxWindow+'|'+ir[ir.length-1].path;
    if(sig===wxSig&&wxFrames.length)return;
    var frms=ir.map(function(f){return{tileUrl:host+f.path+'/256/{z}/{x}/{y}/0/0_0.png',maxz:6,time:f.time,nowcast:false};});
    wxSig=sig;
    mountWxFrames(frms,'Satélite IR',null);
  }).catch(function(e){if(ver===wxVersion&&(!e||e.name!=='AbortError'))setWxBar('Satélite sin conexión','OFFLINE','badge-stale');});
}
function loadMergedGoes(opt,ver,fallbackLibre){
  // NOAA GeoColor cubre toda América: se usa a cualquier zoom (antes, zoom<4.5 caía a IR gris).
  var base='https://satellitemaps.nesdis.noaa.gov/arcgis/rest/services/MERGEDGC_Last_24hr/ImageServer';
  var q=base+'/query?f=json&where=1%3D1&outFields=objectid,start_time&orderByFields=start_time+DESC&resultRecordCount=5&returnGeometry=false';
  fetch(q,opt).then(function(r){if(!r.ok)throw new Error(r.status);return r.json();}).then(function(d){
    if(ver!==wxVersion)return;
    var feats=(d&&d.features?d.features:[]).filter(function(ft){return ft.attributes&&ft.attributes.start_time;}).slice(0,5).reverse();
    if(!feats.length){if(fallbackLibre)loadLibreWxrSat(opt,ver);else setWxBar('Sin capturas satelitales','OFFLINE','badge-stale');return;}
    var newest=feats[feats.length-1].attributes.start_time;
    // NOAA GeoColor suele ser la fuente satelital más fresca disponible.
    // Solo cae a LibreWXR IR si NOAA está realmente caducado (>100 min) o falla.
    if(fallbackLibre&&Date.now()-newest>100*60*1000){loadLibreWxrSat(opt,ver);return;}
    var b=map.getBounds();
    // Encuadre real (con 10% de margen) para que la textura tenga resolución suficiente
    // al hacer zoom-in y las nubes NO desaparezcan por sobredimensionado.
    var spanLon=Math.max(0.02,b.getEast()-b.getWest()),spanLat=Math.max(0.02,b.getNorth()-b.getSouth());
    var padLon=Math.max(0.015,spanLon*0.04),padLat=Math.max(0.015,spanLat*0.04);
    var west=Math.max(-179.5,b.getWest()-padLon),east=Math.min(179.5,b.getEast()+padLon);
    var south=Math.max(-65,b.getSouth()-padLat),north=Math.min(65,b.getNorth()+padLat);
    lastGoesBounds={w:west,e:east,s:south,n:north};lastGoesZoom=map.getZoom();
    var sig='MERGEDGC|'+wxWindow+'|'+map.getZoom().toFixed(1)+'|'+b.toString()+'|'+newest;
    if(sig===wxSig&&wxFrames.length)return;
    var sw=to3857(west,south),ne=to3857(east,north),coords=[[west,north],[east,north],[east,south],[west,south]];
    // Ajusta la resolución al aspecto real en Mercator 3857 para evitar nubes estiradas en vertical.
    var pxSize=(typeof lowRam!=='undefined'&&lowRam)?512:1024;
    var dx=Math.max(1,ne[0]-sw[0]),dy=Math.max(1,ne[1]-sw[1]),wPx=pxSize,hPx=pxSize;
    if(dx>=dy){hPx=Math.max(256,Math.round(pxSize*(dy/dx)));}else{wPx=Math.max(256,Math.round(pxSize*(dx/dy)));}
    var frms=feats.map(function(ft){
      var a=ft.attributes,mr=JSON.stringify({mosaicMethod:'esriMosaicLockRaster',lockRasterIds:[a.objectid]});
      var url=base+'/exportImage?bbox='+[sw[0],sw[1],ne[0],ne[1]].join(',')+'&bboxSR=3857&imageSR=3857&size='+wPx+','+hPx+'&adjustAspectRatio=false&format=png32&f=image&mosaicRule='+encodeURIComponent(mr);
      return{imgUrl:url,coords:coords,time:Math.round(a.start_time/1000),nowcast:false};
    });
    preloadBlobs(frms,opt,ver).then(function(ready){
      if(ver!==wxVersion){ready.forEach(function(f){try{URL.revokeObjectURL(f.imgUrl);}catch(_){}});return;}
      // Usa IR solo si NOAA no entregó NINGUNA captura (con 1+ mantiene color y anima).
      if(!ready.length){if(fallbackLibre){loadLibreWxrSat(opt,ver);}else{setWxBar('Sin capturas satelitales','OFFLINE','badge-stale');}return;}
      wxSig=sig;
      mountWxFrames(ready,'Satélite',null);
    });
  }).catch(function(e){if(ver===wxVersion&&(!e||e.name!=='AbortError')){if(fallbackLibre)loadLibreWxrSat(opt,ver);else setWxBar('Satélite sin conexión','OFFLINE','badge-stale');}});
}
function loadNoaaSat(force){
  var ver=wxVersion;
  if(!wxFrames.length)setWxBar('Cargando nubes en vivo…','CARGANDO','badge-hist');
  // Si quedaron mosaicos IR de LibreWXR y ya estamos en zoom urbano, se retiran
  // de inmediato para que no se vean cuadrados mientras llega NOAA.
  if(wxFrames.length&&!lastGoesBounds&&!libreWxrAllowed()){
    clearWxLayers();setWxBar('Cargando nubes en vivo…','CARGANDO','badge-hist');
  }
  // No abortamos la descarga en curso: abortar durante el zoom dejaba <2 frames NOAA
  // y forzaba el IR gris. Los blobs viejos se revocan al montar (clearWxLayers).
  if(!wxAbort)wxAbort=typeof AbortController!=='undefined'?new AbortController():null;
  var opt=wxAbort?{signal:wxAbort.signal,cache:'no-store'}:{cache:'no-store'};
  var ctr=map?map.getCenter():null;
  var fb=libreWxrAllowed();
  if(ctr&&ctr.lng>=-135&&ctr.lng<=-15){loadMergedGoes(opt,ver,fb);return;}
  loadLibreWxrSat(opt,ver);
}
''';
}

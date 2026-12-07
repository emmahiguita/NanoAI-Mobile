/// Fuentes satelitales del modo Nubes sobre toda la geometría del mapa en tiempo real.
/// QUÉ HACE: Carga nubes satelitales reales en mosaicos continuos (NOAA GeoColor en América/Pacífico
///           y LibreWXR IR Global en el resto del mundo) sin recortes por sección ni bloqueos.
/// CÓMO FUNCIONA: Usa `{bbox-epsg-3857}` + `format=jpgpng` (512 px, ~36 KB/mosaico) directo en
///                MapLibre GL para que las nubes cubran todo el mapa al mover o hacer zoom.
/// POR QUÉ EXISTE: Reemplaza la descarga bloqueante de 6 PNG32 por viewport que tardaba varios
///                 segundos y recargaba "por secciones" en cada desplazamiento (< 115 líneas).
library;

/// Genera las funciones JS de descarga satelital en mosaicos continuos sobre MapLibre GL JS v5.
abstract final class NanoSiataGoesJs {
  static String build() => r'''
var lastSatProvider='';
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
// Cobertura real verificada de NOAA MERGEDGC (GOES-East + GOES-West):
// cubre toda América, Atlántico occidental y Pacífico hasta el meridiano 150°E.
function inNoaaGoesFootprint(ctr){
  if(!ctr||Math.abs(ctr.lat)>72)return false;
  return ctr.lng<=-12||ctr.lng>=150;
}
// Con mosaicos continuos MapLibre cubre todo el mapa sin recargar por secciones;
// solo recarga si el usuario cruza entre el hemisferio NOAA y el resto del planeta.
function goesCoversViewport(){
  if(!wxFrames.length||!map||!lastSatProvider)return false;
  var want=inNoaaGoesFootprint(map.getCenter())?'noaa':'librewxr';
  return lastSatProvider===want;
}
// Cobertura satelital global (Europa, África, Asia, Oceanía o respaldo de NOAA).
function loadLibreWxrSat(opt,ver){
  getLibreWxrManifest(opt).then(function(d){
    if(ver!==wxVersion)return;
    var host=d.host||'https://api.librewxr.net';
    var maxF=(typeof lowRam!=='undefined'&&lowRam)?4:6;
    var ir=(d.satellite&&d.satellite.infrared?d.satellite.infrared:[]).slice(-maxF);
    if(!ir.length){setWxBar('Sin capturas satelitales','OFFLINE','badge-stale');return;}
    var sig='SATIR|'+wxWindow+'|'+ir[ir.length-1].path;
    if(sig===wxSig&&wxFrames.length)return;
    var frms=ir.map(function(f){
      return{tileUrl:host+f.path+'/256/{z}/{x}/{y}/0/0_0.png',tileSize:256,maxz:6,time:f.time,nowcast:false,isGeoColor:false};
    });
    lastSatProvider='librewxr';
    wxSig=sig;
    mountWxFrames(frms,'Satélite IR Global');
  }).catch(function(e){
    if(ver===wxVersion&&(!e||e.name!=='AbortError'))setWxBar('Satélite sin conexión','OFFLINE','badge-stale');
  });
}
// Mosaicos continuos NOAA GeoColor (`jpgpng` ~36 KB): carga en <1 s y cubre todo el mapa.
function loadMergedGoes(opt,ver){
  var base='https://satellitemaps.nesdis.noaa.gov/arcgis/rest/services/MERGEDGC_Last_24hr/ImageServer';
  var maxF=(typeof lowRam!=='undefined'&&lowRam)?4:5;
  var q=base+'/query?f=json&where=1%3D1&outFields=objectid,start_time&orderByFields=start_time+DESC&resultRecordCount='+maxF+'&returnGeometry=false';
  fetch(q,opt).then(function(r){if(!r.ok)throw new Error(r.status);return r.json();}).then(function(d){
    if(ver!==wxVersion)return;
    var feats=(d&&d.features?d.features:[]).filter(function(ft){return ft.attributes&&ft.attributes.start_time;}).slice(0,maxF).reverse();
    if(!feats.length){loadLibreWxrSat(opt,ver);return;}
    var newest=feats[feats.length-1].attributes.start_time;
    if(Date.now()-newest>100*60*1000){loadLibreWxrSat(opt,ver);return;}
    var sig='MERGEDGC_TILES|'+newest;
    if(sig===wxSig&&wxFrames.length)return;
    var tSize=(typeof lowRam!=='undefined'&&lowRam)?256:512;
    var frms=feats.map(function(ft){
      var a=ft.attributes,mr=JSON.stringify({mosaicMethod:'esriMosaicLockRaster',lockRasterIds:[a.objectid]});
      var url=base+'/exportImage?bbox={bbox-epsg-3857}&bboxSR=3857&imageSR=3857&size='+tSize+','+tSize+'&format=jpgpng&f=image&mosaicRule='+encodeURIComponent(mr);
      return{tileUrl:url,tileSize:tSize,maxz:10,time:Math.round(a.start_time/1000),nowcast:false,isGeoColor:true};
    });
    lastSatProvider='noaa';
    wxSig=sig;
    mountWxFrames(frms,'Satélite GeoColor');
  }).catch(function(e){
    if(ver===wxVersion&&(!e||e.name!=='AbortError'))loadLibreWxrSat(opt,ver);
  });
}
function loadNoaaSat(force){
  var ver=wxVersion;
  if(!wxFrames.length)setWxBar('Cargando nubes en vivo…','CARGANDO','badge-hist');
  if(!wxAbort)wxAbort=typeof AbortController!=='undefined'?new AbortController():null;
  var opt=wxAbort?{signal:wxAbort.signal,cache:'no-store'}:{cache:'no-store'};
  var ctr=map?map.getCenter():null;
  if(inNoaaGoesFootprint(ctr)){loadMergedGoes(opt,ver);return;}
  loadLibreWxrSat(opt,ver);
}
''';
}

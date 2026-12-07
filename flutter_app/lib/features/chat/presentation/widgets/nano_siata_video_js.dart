// nano_siata_video_js.dart — Reproductor multiprotocolo en vivo (HLS/MP4/YouTube/MJPEG) + Hub.
// QUÉ HACE: Reproduce flujos reales `.m3u8` (HLS vía `hls.js` bajo demanda), `.mp4`/`.webm` nativo,
//           YouTube Live 24/7 (`<iframe>`) y MJPEG/foto dentro de `#cam-card`, y gestiona `#vid-hub`.
// CÓMO FUNCIONA: Carga `hls.js` solo cuando hace falta, convierte URLs YouTube/canal a embed sin
//                cookies, persiste cámaras propias en `localStorage` y libera todo en `stopCamVideo`.
// POR QUÉ EXISTE: Permite ver vídeo continuo real 24/7 sin sobrecargar el mapa base (< 150 líneas).
library;

import 'nano_siata_server_status_js.dart';

/// Genera el reproductor multiprotocolo de vídeo en vivo y el hub de cámaras 24/7.
abstract final class NanoSiataVideoJs {
  static String build() => '${NanoSiataServerStatusJs.build()}\n${r'''
var videoSession=0,activeHls=null,hlsLoading=null,vidStorageKey='nano_live_cams_v1';

function loadHlsLib(){
  if(window.Hls)return Promise.resolve(window.Hls);
  if(hlsLoading)return hlsLoading;
  hlsLoading=new Promise(function(resolve,reject){
    var s=document.createElement('script');
    s.src='https://cdn.jsdelivr.net/npm/hls.js@1.5.17/dist/hls.min.js';
    s.onload=function(){resolve(window.Hls);};
    s.onerror=function(){hlsLoading=null;reject(new Error('hls load error'));};
    document.head.appendChild(s);
  });
  return hlsLoading;
}

function toYoutubeEmbed(url){
  if(!url)return null;
  var orig=(location.origin&&location.origin!=='null')?'&origin='+encodeURIComponent(location.origin):'';
  if(url.indexOf('yt-channel:')===0){
    var ch=url.slice(11).trim();
    return ch?'https://www.youtube.com/embed/live_stream?channel='+encodeURIComponent(ch)+'&autoplay=1&mute=1&playsinline=1&rel=0'+orig:null;
  }
  var m=url.match(/(?:youtube\.com\/(?:watch\?v=|live\/|embed\/)|youtu\.be\/)([\w-]{11})/);
  if(!m)return null;
  return 'https://www.youtube.com/embed/'+m[1]+'?autoplay=1&mute=1&playsinline=1&rel=0'+orig;
}

// Invalida callbacks pendientes y desasocia los eventos antes de vaciar el medio.
function stopCamVideo(){
  ++videoSession;
  if(activeHls){try{activeHls.destroy();}catch(_){}activeHls=null;}
  var v=document.getElementById('cam-vid'),yt=document.getElementById('cam-yt');
  if(v){v.onerror=null;try{v.pause();v.removeAttribute('src');v.load();}catch(_){}v.style.display='none';}
  if(yt){try{yt.src='about:blank';}catch(_){}yt.style.display='none';}
}

// Respeta la URL publicada y conserva el botón de reproducir si Android limita el inicio automático.
function playCamVideo(url,onFallback){
  var v=document.getElementById('cam-vid'),yt=document.getElementById('cam-yt'),img=document.getElementById('cam-img');
  if(!url){if(onFallback)onFallback();return;}
  stopCamVideo();
  var session=videoSession;
  function failed(){
    if(session!==videoSession)return;
    stopCamVideo();
    if(onFallback)onFallback();
  }
  var ytUrl=toYoutubeEmbed(url);
  var mw=document.getElementById('cam-media-wrap');
  if(yt&&ytUrl){
    if(img)img.style.display='none';if(mw)mw.style.display='none';
    yt.style.display='block';yt.src=ytUrl;return;
  }
  if(!v){if(onFallback)onFallback();return;}
  if(img)img.style.display='none';if(mw)mw.style.display='none';
  v.style.display='block';v.controls=true;v.onerror=failed;
  if(/\.m3u8(\?|$)/i.test(url)){
    // Android puede anunciar HLS nativo y aun así rechazar la lista o el primer segmento.
    function playHlsWithMse(){
      if(session!==videoSession)return;
      v.onerror=null;v.pause();v.removeAttribute('src');v.load();
      loadHlsLib().then(function(Hls){
        if(session!==videoSession)return;
        if(!Hls||!Hls.isSupported()){failed();return;}
        v.onerror=failed;
        activeHls=new Hls({lowLatencyMode:true,maxBufferLength:8});
        activeHls.on(Hls.Events.ERROR,function(_,d){if(d&&d.fatal)failed();});
        activeHls.on(Hls.Events.MANIFEST_PARSED,function(){
          if(session===videoSession)v.play().catch(function(){});
        });
        activeHls.loadSource(url);activeHls.attachMedia(v);
      }).catch(failed);
    }
    if(v.canPlayType('application/vnd.apple.mpegurl')){
      v.onerror=playHlsWithMse;v.src=url;v.play().catch(function(){});
    }else{
      playHlsWithMse();
    }
    return;
  }
  v.src=url;
  v.play().catch(function(){});
}

// El hub conserva el origen y la descripción del clip durante la reproducción.
function openLiveVideoStream(title,url,meta){
  shownCamera=null;document.getElementById('cam-picker').hidden=true;
  if(typeof closeOtherDialogs==='function')closeOtherDialogs('cam-card');
  if(typeof setCamMinimized==='function')setCamMinimized(false);
  var loc=document.getElementById('cam-loc');if(loc){loc.textContent='';loc.style.display='none';}
  var fly=document.getElementById('cam-fly');if(fly)fly.style.display='none';
  var hub=document.getElementById('vid-hub');if(hub)hub.style.display='none';
  if(typeof stopCamRefresh==='function')stopCamRefresh();
  var camCard=document.getElementById('cam-card'),ctrls=document.getElementById('cam-ctrls');
  if(!camCard)return;
  document.getElementById('cam-title').textContent='Vídeo · '+(title||'En vivo');
  if(ctrls)ctrls.style.display='none';
  document.getElementById('cam-meta').textContent=meta||'Transmisión continua en vivo';
  camCard.style.display='block';
  if(typeof syncDialogChrome==='function')syncDialogChrome();
  var yt=toYoutubeEmbed(url),isVid=!!yt||/\.(m3u8|mp4|webm)(\?|$)/i.test(url);
  if(isVid){
    playCamVideo(url,function(){document.getElementById('cam-meta').textContent='Stream no disponible ahora · verifica URL';});
  }else if(typeof openCameraModal==='function'){
    openCameraModal({url:url,name:title,source:'Cámara personalizada',lensLabel:'Fuente añadida'});
  }
}

function loadCustomCams(){try{return JSON.parse(localStorage.getItem(vidStorageKey)||'[]')||[];}catch(_){return[];}}
function saveCustomCams(list){try{localStorage.setItem(vidStorageKey,JSON.stringify(list.slice(0,10)));}catch(_){}}

function renderCustomVideoList(){
  var box=document.getElementById('vid-custom');if(!box)return;
  var list=loadCustomCams();box.innerHTML='';
  list.forEach(function(it,idx){
    var row=document.createElement('div');row.className='vid-item';
    var open=document.createElement('button');open.type='button';open.className='vid-go';
    open.textContent='▶ '+it.name;
    open.onclick=function(){openLiveVideoStream(it.name,it.url,'Cámara conectada en vivo');};
    var del=document.createElement('button');del.type='button';del.className='vid-del';del.textContent='✕';
    del.onclick=function(){list.splice(idx,1);saveCustomCams(list);renderCustomVideoList();};
    row.appendChild(open);row.appendChild(del);box.appendChild(row);
  });
}

// Los accesos abren un medio concreto o el reproductor oficial que exige el proveedor.
function bindVideoHub(){
  var btn=document.getElementById('vid-btn'),hub=document.getElementById('vid-hub'),close=document.getElementById('vid-close');
  var addBtn=document.getElementById('vid-add-btn'),pre=document.getElementById('vid-presets');
  if(btn&&hub)btn.onclick=function(){var open=hub.style.display!=='block';if(open&&typeof closeOtherDialogs==='function')closeOtherDialogs('vid-hub');hub.style.display=open?'block':'none';if(open&&typeof checkWeatherServerStatus==='function')checkWeatherServerStatus(false);if(typeof syncDialogChrome==='function')syncDialogChrome();};
  if(close&&hub)close.onclick=function(){hub.style.display='none';if(typeof syncDialogChrome==='function')syncDialogChrome();};
  if(pre){
    var presets=[
      {t:'Näätämö, Finlandia · Foto vial',photo:{
        name:'Inari · Carretera 92, Näätämö',source:'Fintraffic / Digitraffic · CC BY 4.0',
        url:'https://weathercam.digitraffic.fi/C1451601.jpg',lensLabel:'Actualización aproximada cada 10 min'
      }},
      {t:'FAA · Abrir mapa de cámaras meteorológicas',official:'faa'},
      {t:'Windy · Abrir directorio de webcams',official:'windy'},
      {t:'Bogotá Norte · Av. Cra 9 (24/7)',u:'https://www.youtube.com/watch?v=RffSLJ-aRJU',m:'YouTube Live · Bogotá Usaquén · 4.7420, -74.0288'},
      {t:'Nevado del Ruiz · SGC (24/7)',u:'https://www.youtube.com/live/nG3PLwciH2A',m:'Servicio Geológico Colombiano · cámara térmica OVSMA · PNN Los Nevados'},
      {t:'Explorar PNN Los Nevados y Eje Cafetero',fly:[5.0715,-75.5244,'Manizales · PNN Los Nevados']},
      // Emisiones HLS de Caltrans publicadas en el catálogo CCTV del distrito 3.
      {t:'Sacramento · I-5 Pocket Rd',u:'https://wzmedia.dot.ca.gov/D3/5_Pocket_Rd_OC_SAC5_SB.stream/playlist.m3u8',m:'Caltrans D3 · Vídeo HLS en directo'},
      {t:'Sacramento · I-5 Florin Rd',u:'https://wzmedia.dot.ca.gov/D3/5_Florin_Rd_SAC5_MD.stream/playlist.m3u8',m:'Caltrans D3 · Vídeo HLS en directo'},
      {t:'Sacramento · I-5 Gloria Dr',u:'https://wzmedia.dot.ca.gov/D3/5_Gloria_Dr_SAC5_SB.stream/playlist.m3u8',m:'Caltrans D3 · Vídeo HLS en directo'},
      {t:'Londres · Piccadilly Circus (clip)',u:'https://s3-eu-west-1.amazonaws.com/jamcams.tfl.gov.uk/00001.07450.mp4',m:'Transport for London · Clip de tráfico · 51.50960, -0.13484'},
      {t:'Yellowstone · En directo en el sitio del parque',official:'yellowstone'},
      {t:'Tierra en vivo · NASA ISS (HD 24/7)',u:'yt-channel:UCLA_DiR1FfKNvjuUpBHmylQ',m:'NASA ISS · Vídeo orbital en directo 24/7'},
      {t:'Tierra 4K · Sen Espacio (24/7)',u:'yt-channel:UCkvW_7kp9LJrztmgA4q4bJQ',m:'Sen 4K · Transmisión en vivo 24/7'},
      {t:'Explorar cámaras en el mapa de Londres',fly:[51.5074,-0.1278,'Londres, Reino Unido']},
      {t:'Caribe en vivo · Maho Beach (24/7)',u:'https://www.youtube.com/watch?v=iSeH45R-8R0',m:'YouTube Live 24/7'}
    ];
    pre.innerHTML='';
    presets.forEach(function(p){
      var b=document.createElement('button');b.type='button';b.className='vid-go';b.style.width='100%';b.style.marginTop='4px';
      b.textContent=p.t;
      b.onclick=function(){
        if(p.photo){openCameraModal(p.photo);return;}
        if(p.official){
          var bridge=window.flutter_inappwebview;
          if(bridge)bridge.callHandler('nanoOpenCameraProvider',p.official).then(function(opened){
            if(!opened)b.textContent='No se pudo abrir el visor oficial';
          });
          return;
        }
        if(p.fly){hub.style.display='none';if(typeof syncDialogChrome==='function')syncDialogChrome();if(window.nanoSetPosition)window.nanoSetPosition(p.fly[0],p.fly[1],null,p.fly[2]);return;}
        openLiveVideoStream(p.t,p.u,p.m);
      };
      pre.appendChild(b);
    });
  }
  renderCustomVideoList();
  if(addBtn)addBtn.onclick=function(){
    var uEl=document.getElementById('vid-url-in'),nEl=document.getElementById('vid-name-in');
    var url=(uEl&&uEl.value||'').trim(),name=(nEl&&nEl.value||'').trim()||'Mi cámara en vivo';
    if(!/^https?:\/\//i.test(url))return;
    var list=loadCustomCams();list.unshift({name:name,url:url});saveCustomCams(list);renderCustomVideoList();
    if(uEl)uEl.value='';if(nEl)nEl.value='';
    openLiveVideoStream(name,url,'Cámara conectada en vivo');
  };
}
'''}';
}

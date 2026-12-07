/// Carga fotos reales y conserva en memoria solo cuadros que el navegador pudo decodificar.
abstract final class NanoSiataPhotoJs {
  /// Se ejecuta dentro del visor del mapa y cancela peticiones al cambiar de cámara.
  static String build() => r'''
var photoTicket=0, photoAbort=null, photoClock=null, photoPlayer=null, photoPending=false;
var photoUrl='', photoBase='', photoStatus='', nextPhotoAt=0, photoHistory=new Map();

// Actualiza el texto sin borrar los fallos cuando cambia la cuenta regresiva.
function paintPhotoStatus(){
  var left=Math.max(0,Math.ceil((nextPhotoAt-Date.now())/1000));
  var parts=[photoBase,photoStatus];
  if(nextPhotoAt)parts.push('Siguiente consulta en '+left+' s');
  document.getElementById('cam-meta').textContent=parts.filter(Boolean).join(' · ');
}

// Detiene la secuencia para permitir otra selección o una captura manual.
function stopCamTl(){
  clearInterval(photoPlayer);photoPlayer=null;
  var count=(photoHistory.get(photoUrl)||[]).length;
  var btn=document.getElementById('cam-tl');
  btn.disabled=count<2;
  btn.textContent=count<2?'Secuencia':'Ver secuencia ('+count+')';
}

// Invalida incluso las descargas que terminan después de cerrar el visor.
function stopCamRefresh(){
  ++photoTicket;
  if(photoAbort)photoAbort.abort();
  photoAbort=null;photoPending=false;
  clearInterval(photoClock);photoClock=null;nextPhotoAt=0;
  stopCamTl();photoUrl='';
  stopCamVideo();
}

// Cada entrada es un lienzo acotado: el historial no vuelve a consultar URLs mutables.
function clearCamHist(){photoHistory.clear();}

// Copia píxeles ya decodificados; funciona también con imágenes permitidas sin CORS.
function rememberPhoto(url,img,stamp){
  if(!photoHistory.has(url)&&photoHistory.size>=4)photoHistory.delete(photoHistory.keys().next().value);
  var now=Date.now(), frames=photoHistory.get(url)||[], latest=frames[frames.length-1];
  if(stamp&&latest&&latest.stamp===stamp)return;
  var frame=document.createElement('canvas'), scale=Math.min(1,1440/img.naturalWidth,1080/img.naturalHeight);
  frame.width=Math.max(1,Math.round(img.naturalWidth*scale));
  frame.height=Math.max(1,Math.round(img.naturalHeight*scale));
  frame.getContext('2d').drawImage(img,0,0,frame.width,frame.height);
  var entry={canvas:frame,stamp:stamp,ts:now,time:new Date().toLocaleTimeString('es-CO')};
  if(!stamp&&latest&&(now-latest.ts)<20000)frames[frames.length-1]=entry;
  else{frames.push(entry);if(frames.length>6)frames.shift();}
  photoHistory.set(url,frames);stopCamTl();
}

// Un límite de espera también cubre la etiqueta img cuando el servidor no admite CORS.
function decodePhoto(src,signal){
  return new Promise(function(resolve,reject){
    var image=new Image();
    function finish(error){
      clearTimeout(timer);signal.removeEventListener('abort',cancel);
      image.onload=image.onerror=null;
      if(error){image.removeAttribute('src');reject(error);}else resolve(image);
    }
    function cancel(){finish(new Error('Carga cancelada'));}
    var timer=setTimeout(cancel,20000);
    image.onload=function(){finish(image.naturalWidth>0?null:new Error('Foto vacía'));};
    image.onerror=function(){finish(new Error('Sin imagen'));};
    signal.addEventListener('abort',cancel,{once:true});
    if(signal.aborted){cancel();return;}
    image.src=src;
  });
}

// Prueba la URL publicada y valida los píxeles antes de sustituir la foto visible.
async function loadCamPhoto(){
  if(!photoUrl||photoPending)return;
  var url=photoUrl,ticket=photoTicket,abort=new AbortController(),objectUrl=null,stamp='';
  photoPending=true;photoAbort=abort;
  var fetchTimeout=setTimeout(function(){abort.abort();},7000);
  try{
    var img, uri=new URL(url);
    var noCors=/(^|\.)(siata\.gov\.co|medellin\.gov\.co|sgc\.gov\.co)$/i.test(uri.hostname);
    if(noCors){
      if(!uri.search&&/\.(jpg|jpeg|png|webp)$/i.test(uri.pathname))uri.searchParams.set('t',Date.now());
      img=await decodePhoto(uri.href,abort.signal);
    }else{
      try{
        var r=await fetch(url,{cache:'no-store',signal:abort.signal});
        if(!r.ok)throw new Error('HTTP '+r.status);
        var blob=await r.blob();
        objectUrl=URL.createObjectURL(blob);
        img=await decodePhoto(objectUrl,abort.signal);
        stamp=r.headers.get('Last-Modified')||r.headers.get('ETag')||'';
      }catch(e){
        if(ticket!==photoTicket)return;
        clearTimeout(fetchTimeout);
        photoAbort=new AbortController();
        if(!uri.search&&/\.(jpg|jpeg|png|webp)$/i.test(uri.pathname))uri.searchParams.set('t',Date.now());
        img=await decodePhoto(uri.href,photoAbort.signal);
      }
    }
    if(ticket!==photoTicket)return;
    img.id='cam-img';img.alt='Fotografía de la cámara seleccionada';
    document.getElementById('cam-img').replaceWith(img);
    var mw=document.getElementById('cam-media-wrap');if(mw)mw.style.display='block';
    if(typeof syncCamAspect==='function')syncCamAspect();
    photoStatus='Imagen recibida a las '+new Date().toLocaleTimeString('es-CO');
    rememberPhoto(url,img,stamp);
  }catch(e){
    if(ticket===photoTicket){
      var isSimm=/medellin\.gov\.co/i.test(url);
      photoStatus=isSimm
        ?'Servidor de cámaras viales SIMM sin respuesta en este momento. Prueba una cámara SIATA o pulsa Actualizar.'
        :'Sin imagen en esta consulta. Elige otra cámara o pulsa Actualizar.';
    }
  }finally{
    clearTimeout(fetchTimeout);if(objectUrl)URL.revokeObjectURL(objectUrl);
    if(ticket===photoTicket){photoPending=false;photoAbort=null;nextPhotoAt=Date.now()+60000;paintPhotoStatus();}
  }
}

// Consulta cada minuto mientras el visor está visible y la secuencia está detenida.
function startPhoto(url,meta){
  photoUrl=url;photoBase=meta;photoStatus='Cargando foto…';nextPhotoAt=0;
  var img=document.getElementById('cam-img'),mw=document.getElementById('cam-media-wrap');
  img.style.display='none';if(mw)mw.style.display='none';document.getElementById('cam-ctrls').style.display='flex';
  stopCamTl();paintPhotoStatus();loadCamPhoto();
  photoClock=setInterval(function(){
    if(document.hidden||photoPlayer||photoPending)return;
    if(Date.now()>=nextPhotoAt)loadCamPhoto();
    paintPhotoStatus();
  },1000);
}

// Reproduce únicamente las consultas correctas y etiqueta su hora de recepción.
function toggleCamTimelapse(){
  var frames=photoHistory.get(photoUrl)||[];
  if(photoPlayer){stopCamTl();loadCamPhoto();return;}
  if(frames.length<2||photoPending)return;
  var index=0;document.getElementById('cam-tl').textContent='Pausar';
  photoPlayer=setInterval(function(){
    if(document.hidden)return;
    var f=frames[index++%frames.length],node=f.canvas;
    var prev=document.getElementById('cam-img');prev.removeAttribute('id');
    node.id='cam-img';node.style.display='block';prev.replaceWith(node);
    var mw=document.getElementById('cam-media-wrap');if(mw)mw.style.display='block';
    if(typeof syncCamAspect==='function')syncCamAspect();
    document.getElementById('cam-meta').textContent='Secuencia · Imagen recibida a las '+f.time;
  },700);
}
''';
}

// nano_siata_photo_zoom_js.dart — Zoom hiper avanzado (1x–16x) con punto focal y cero bordes negros.
// QUÉ HACE: Permite pellizco (pinch focal), doble toque (1x → 3x → 6x → 1x), paneo acotado al
//           rectángulo real de la imagen (sin desplazar franjas negras) y vista pantalla completa.
// CÓMO FUNCIONA: Ajusta `aspectRatio` de `#cam-media-wrap` al tamaño natural de cada foto y
//                calcula `maxX`/`maxY` sobre el área renderizada real (`visW`/`visH`).
// POR QUÉ EXISTE: Permite inspeccionar lluvia, charcos y nubes al máximo detalle (< 130 líneas).
library;

/// Genera la lógica JS de zoom hiper avanzado (hasta 16×) y encuadre sin recortes en `#cam-card`.
abstract final class NanoSiataPhotoZoomJs {
  static String build() => r'''
var camScale=1, camPanX=0, camPanY=0;
var camTouchMode='', camStartDist=0, camStartScale=1, camStartX=0, camStartY=0, camLastTap=0;
var camPinchMidX=0, camPinchMidY=0;

function getCamNaturalSize(){
  var img=document.getElementById('cam-img');
  if(!img)return{w:16,h:10};
  var nw=img.naturalWidth||img.width||16, nh=img.naturalHeight||img.height||10;
  return{w:nw>0?nw:16,h:nh>0?nh:10};
}

function syncCamAspect(){
  var wrap=document.getElementById('cam-media-wrap'),card=document.getElementById('cam-card');
  if(!wrap)return;
  var nat=getCamNaturalSize();
  if(!card||!card.classList.contains('fullscreen')){
    wrap.style.aspectRatio=nat.w+' / '+nat.h;
  }else{
    wrap.style.aspectRatio='';
  }
  applyCamZoom();
}

function applyCamZoom(){
  var wrap=document.getElementById('cam-media-wrap');
  var stage=document.getElementById('cam-zoom-stage');
  var lbl=document.getElementById('cam-zreset');
  if(!wrap||!stage)return;
  camScale=Math.max(1,Math.min(16,camScale));
  if(camScale<=1.01){camScale=1;camPanX=0;camPanY=0;}
  var ww=wrap.clientWidth||1, wh=wrap.clientHeight||1;
  var nat=getCamNaturalSize(), imgRatio=nat.w/nat.h, boxRatio=ww/wh;
  var visW=imgRatio>boxRatio?ww:wh*imgRatio;
  var visH=imgRatio>boxRatio?ww/imgRatio:wh;
  var maxX=Math.max(0,(visW*camScale-ww)*0.5);
  var maxY=Math.max(0,(visH*camScale-wh)*0.5);
  camPanX=Math.max(-maxX,Math.min(maxX,camPanX));
  camPanY=Math.max(-maxY,Math.min(maxY,camPanY));
  stage.style.transform='translate3d('+camPanX.toFixed(1)+'px,'+camPanY.toFixed(1)+'px,0) scale('+camScale.toFixed(3)+')';
  if(lbl)lbl.textContent=(camScale<1.05?'1×':(camScale>=10?Math.round(camScale)+'×':camScale.toFixed(1)+'×'));
}

function zoomCamAround(nextScale,clientX,clientY){
  var wrap=document.getElementById('cam-media-wrap');if(!wrap)return;
  var clamped=Math.max(1,Math.min(16,nextScale));
  var ratio=clamped/camScale;
  if(clientX!=null&&clientY!=null){
    var r=wrap.getBoundingClientRect();
    var dx=clientX-(r.left+r.width*0.5), dy=clientY-(r.top+r.height*0.5);
    camPanX=dx-(dx-camPanX)*ratio;
    camPanY=dy-(dy-camPanY)*ratio;
  }
  camScale=clamped;applyCamZoom();
}

function resetCamZoom(){camScale=1;camPanX=0;camPanY=0;applyCamZoom();}

function toggleCamFullscreen(){
  var card=document.getElementById('cam-card'),btn=document.getElementById('cam-full');
  if(!card)return;
  if(card.classList.contains('minimized')&&typeof setCamMinimized==='function')setCamMinimized(false);
  var fs=card.classList.toggle('fullscreen');
  if(btn){btn.textContent=fs?'⤡':'⤢';btn.setAttribute('aria-label',fs?'Reducir vista':'Ampliar foto');}
  setTimeout(syncCamAspect,35);
}

function bindCamPhotoZoom(){
  var wrap=document.getElementById('cam-media-wrap');if(!wrap)return;
  function touchDist(t){return Math.hypot(t[0].clientX-t[1].clientX,t[0].clientY-t[1].clientY);}
  wrap.addEventListener('touchstart',function(e){
    var card=document.getElementById('cam-card');
    if(card&&card.classList.contains('minimized'))return;
    if(e.target&&e.target.closest&&e.target.closest('.cam-zoom-pill'))return;
    e.stopPropagation();
    if(e.touches.length===2){
      camTouchMode='pinch';camStartDist=Math.max(10,touchDist(e.touches));camStartScale=camScale;
      camPinchMidX=(e.touches[0].clientX+e.touches[1].clientX)*0.5;
      camPinchMidY=(e.touches[0].clientY+e.touches[1].clientY)*0.5;
    }else if(e.touches.length===1){
      var now=Date.now(),tx=e.touches[0].clientX,ty=e.touches[0].clientY;
      if(now-camLastTap<280){
        camLastTap=0;
        var next=camScale<2.2?3.0:(camScale<5.2?6.0:1.0);
        if(next<=1.01)resetCamZoom();else zoomCamAround(next,tx,ty);
        e.preventDefault();return;
      }
      camLastTap=now;
      if(camScale>1.01){camTouchMode='pan';camStartX=tx-camPanX;camStartY=ty-camPanY;}
      else camTouchMode='';
    }
  },{passive:false});
  wrap.addEventListener('touchmove',function(e){
    var card=document.getElementById('cam-card');
    if(card&&card.classList.contains('minimized'))return;
    if(e.target&&e.target.closest&&e.target.closest('.cam-zoom-pill'))return;
    if(camTouchMode==='pinch'&&e.touches.length===2){
      e.preventDefault();e.stopPropagation();
      var ns=camStartScale*(touchDist(e.touches)/camStartDist);
      zoomCamAround(ns,camPinchMidX,camPinchMidY);
    }else if(camTouchMode==='pan'&&e.touches.length===1&&camScale>1.01){
      e.preventDefault();e.stopPropagation();
      camPanX=e.touches[0].clientX-camStartX;camPanY=e.touches[0].clientY-camStartY;applyCamZoom();
    }
  },{passive:false});
  wrap.addEventListener('touchend',function(e){
    if(e.touches.length<2&&camTouchMode==='pinch')camTouchMode='';
    if(e.touches.length===0)camTouchMode='';
  });
  wrap.addEventListener('wheel',function(e){
    e.preventDefault();e.stopPropagation();
    zoomCamAround(camScale*(e.deltaY<0?1.25:0.8),e.clientX,e.clientY);
  },{passive:false});
  var zIn=document.getElementById('cam-zin'),zOut=document.getElementById('cam-zout');
  var zRst=document.getElementById('cam-zreset'),fullBtn=document.getElementById('cam-full');
  if(zIn)zIn.onclick=function(e){e.stopPropagation();zoomCamAround(camScale*1.5,null,null);};
  if(zOut)zOut.onclick=function(e){e.stopPropagation();zoomCamAround(camScale/1.5,null,null);};
  if(zRst)zRst.onclick=function(e){e.stopPropagation();resetCamZoom();};
  if(fullBtn)fullBtn.onclick=function(e){e.stopPropagation();toggleCamFullscreen();};
}
''';
}

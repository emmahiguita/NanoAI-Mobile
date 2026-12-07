/// Conserva el cuadro visible mientras llegan los mosaicos del siguiente.
abstract final class NanoSiataFramePlaybackJs {
  static String build() => r'''
var wxTimer=null,wxPrepared=-1,wxOutgoing=-1,wxWait=0,wxHold=0,wxDeadline=0,wxReadySince=0;

// Lluvia abre en observación fija; Nubes conserva su reproducción habitual.
function selectWxMode(mode){
  // Lluvia y Nubes se reproducen automáticamente (el usuario puede pausar).
  if(wxMode!==mode)wxPlaying=(mode==='radar'||mode==='nubes')&&!wxReduced;
  wxMode=mode;
}

// El bucle conserva el tipo de dato seleccionado: observación o pronóstico.
function nextWxInSeries(i){
  var projected=wxFrames[i].nowcast;
  for(var next=i+1;next<wxFrames.length;next++){
    if(wxFrames[next].nowcast===projected)return next;
  }
  // Envuelve al primer frame del mismo tipo: evita quedarse clavado en el último observado
  // (era la causa de que el radar/nubes no avanzaran y siempre mostraran la misma forma).
  for(var first=0;first<i;first++){
    if(wxFrames[first].nowcast===projected)return first;
  }
  return i;
}

function normalizeWxIndex(i){
  return ((i%wxFrames.length)+wxFrames.length)%wxFrames.length;
}

function setWxOpacity(i,opacity,duration){
  if(i<0||!map||!map.getLayer(wxLayerId(i)))return;
  map.setPaintProperty(wxLayerId(i),'raster-opacity-transition',{duration:duration});
  map.setPaintProperty(wxLayerId(i),'raster-opacity',opacity);
}

// Una opacidad mínima hace que MapLibre solicite solo una fuente adicional.
function prepareWxFrame(i){
  if(wxPrepared===i)return;
  if(wxPrepared>=0&&wxPrepared!==wxIdx)setWxOpacity(wxPrepared,0,0);
  wxPrepared=i;
  if(i!==wxIdx&&i!==wxOutgoing)setWxOpacity(i,0.001,0);
}

// El fundido simétrico evita que el eco se corte o se quede duplicado al pausar.
function applyWxOpacity(previous,animate){
  if(wxOutgoing!==previous&&wxOutgoing!==wxIdx)setWxOpacity(wxOutgoing,0,0);
  // Fundido suave para movimiento fluido en Lluvia y Nubes (220 ms en lowRam para evitar saturar GPU).
  var duration=animate&&(wxMode==='radar'||wxMode==='nubes')&&!wxReduced?(lowRam?220:600):0;
  if(previous!==wxIdx)setWxOpacity(previous,0,duration);
  setWxOpacity(wxIdx,targetOpacity(),duration);
  wxOutgoing=duration?previous:-1;
  if(wxPrepared===wxIdx)wxPrepared=-1;
}

// Deja exactamente el cuadro seleccionado al pausar, ocultar o cerrar el visor.
function stopWxAnim(){
  if(wxTimer!==null){clearInterval(wxTimer);wxTimer=null;}
  if(wxStartTimer!==null){clearTimeout(wxStartTimer);wxStartTimer=null;}
  if(wxPrepared!==wxIdx)setWxOpacity(wxPrepared,0,0);
  if(wxOutgoing!==wxIdx)setWxOpacity(wxOutgoing,0,0);
  if(wxOutgoing>=0)setWxOpacity(wxIdx,targetOpacity(),0);
  wxPrepared=-1;wxOutgoing=-1;wxDeadline=0;wxReadySince=0;
}

// Cadencia fluida: nubes satelitales avanzan más ágil (1.35 s) que el radar (1.8 s).
function wxStepDelay(){return wxMode==='nubes'?1350:1800;}

// Mantiene la cadencia y conserva el eco actual si el siguiente tarda más.
function startWxAnim(fromStart){
  stopWxAnim();
  if(!wxFrames.length)return;
  wxHold=0;wxWait=0;
  if(fromStart||wxIdx<0||wxIdx>=wxFrames.length){
    // Arranca SIEMPRE en la observación más reciente (no en el frame más viejo)
    // para que Nubes y Lluvia se sientan en vivo y no "congelados" en histórico.
    var observed=wxFrames.findLastIndex(function(f){return !f.nowcast;});
    showWxFrame(observed>=0?observed:(wxFrames.length-1),false);
  }
  if(!wxPlaying||wxFrames.length<2||document.hidden||(map.isMoving&&map.isMoving()))return;
  var candidate=nextWxInSeries(wxIdx);
  if(candidate===wxIdx)return;
  prepareWxFrame(candidate);wxDeadline=Date.now()+wxStepDelay();wxReadySince=0;
  wxTimer=setInterval(function(){
    if(!wxPlaying||!map||document.hidden||(map.isMoving&&map.isMoving())){stopWxAnim();return;}
    var now=Date.now();if(now<wxDeadline)return;
    if(wxPrepared<0||wxPrepared===wxIdx){prepareWxFrame(nextWxInSeries(wxIdx));wxReadySince=now;}
    var pf=wxFrames[wxPrepared];
    // Los blob: URL ya están precargados en memoria; no bloquean 1.2 s esperando isSourceLoaded.
    var isBlob=!!(pf&&pf.imgUrl&&pf.imgUrl.indexOf('blob:')===0);
    if(!isBlob&&!map.isSourceLoaded(wxSrcId(wxPrepared))){
      if(!wxReadySince)wxReadySince=now;
      if(now-wxReadySince>=1000){
        var forced=wxPrepared;wxHold=0;wxWait=0;wxReadySince=0;
        showWxFrame(forced,true);prepareWxFrame(nextWxInSeries(forced));
        wxDeadline=Date.now()+wxStepDelay();
      }
      return;
    }
    var next=wxPrepared;
    wxHold=0;wxWait=0;wxReadySince=0;showWxFrame(next,true);
    prepareWxFrame(nextWxInSeries(next));
    wxDeadline=Date.now()+wxStepDelay();
  },120);
}

// Devuelve el visor a la última observación y detiene el bucle.
function showLatestObservation(){
  var observed=wxFrames.findLastIndex(function(f){return !f.nowcast;});
  if(observed>=0)scrubWx(observed);
}

function stepWx(d){scrubWx(wxIdx+d);}
function scrubWx(i){wxPlaying=false;syncPlayBtn();stopWxAnim();showWxFrame(i,false);}
// NOWCAST real: estima el vector global entre 2 barridos SIATA (block-matching sobre intensidad)
// y genera cuadros intermedios por ADVECCIÓN (R_k desplazado α·d). Si no hay vector claro, no inventa.
function _ncGrid(img,gw,gh){try{var c=document.createElement('canvas');c.width=gw;c.height=gh;var x=c.getContext('2d',{willReadFrequently:true});x.drawImage(img,0,0,gw,gh);var d=x.getImageData(0,0,gw,gh).data,g=new Float32Array(gw*gh);for(var i=0;i<gw*gh;i++)g[i]=d[i*4+3]/255;return g;}catch(_){return null;}}
function _ncMotion(a,b,gw,gh,D){if(!a||!b)return[0,0];var best=1e18,bx=0,by=0;for(var dy=-D;dy<=D;dy++)for(var dx=-D;dx<=D;dx++){var s=0,n=0;for(var y=D;y<gh-D;y++)for(var x=D;x<gw-D;x++){var av=a[y*gw+x],bv=b[(y-dy)*gw+(x-dx)],w=av+bv;if(w>0.05){var e=av-bv;s+=w*e*e;n+=w;}}if(n>0){var sc=s/n;if(sc<best){best=sc;bx=dx;by=dy;}}}return[bx,by];}
function _ncWarp(a,b,dx,dy,alpha){try{var c=document.createElement('canvas');c.width=a.naturalWidth;c.height=a.naturalHeight;var x=c.getContext('2d');x.drawImage(a,dx,dy);x.globalAlpha=alpha;x.drawImage(b,0,0);return c.toDataURL('image/webp',0.82);}catch(_){return null;}}
function buildNowcast(frames,done){
  if(!frames||frames.length<2){done(frames);return;}
  var imgs=[],i=0;(function next(){if(i>=frames.length){expand();return;}var im=new Image();im.onload=function(){imgs.push(im);i++;next();};im.onerror=function(){imgs.push(null);i++;next();};im.src=frames[i].imgUrl;})();
  function expand(){var out=[];for(var j=0;j<frames.length;j++){out.push(frames[j]);if(j<frames.length-1&&imgs[j]&&imgs[j+1]){var gw=48,gh=48,ga=_ncGrid(imgs[j],gw,gh),gb=_ncGrid(imgs[j+1],gw,gh),d=_ncMotion(ga,gb,gw,gh,5);var sxp=d[0]*(imgs[j].naturalWidth/gw),syp=d[1]*(imgs[j].naturalHeight/gh);if(Math.abs(sxp)+Math.abs(syp)>=1){for(var k=1;k<=3;k++){var a=k/4,u=_ncWarp(imgs[j],imgs[j+1],sxp*a,syp*a,a);if(u)out.push({imgUrl:u,coords:frames[j].coords,time:frames[j].time+(frames[j+1].time-frames[j].time)*a,receipt:frames[j].receipt,nowcast:false});}}}}done(out);}
}
''';
}

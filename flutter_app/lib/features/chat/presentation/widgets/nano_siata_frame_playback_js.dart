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
  // Fundido suave también en Nubes para que las nubes se transformen con fluidez entre cuadros.
  var duration=animate&&(wxMode==='radar'||wxMode==='nubes')&&!wxReduced&&!lowRam?700:0;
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
  prepareWxFrame(candidate);wxDeadline=Date.now()+2400;wxReadySince=0;
  wxTimer=setInterval(function(){
    if(!wxPlaying||!map||document.hidden||(map.isMoving&&map.isMoving())){stopWxAnim();return;}
    var now=Date.now();if(now<wxDeadline)return;
    if(wxPrepared<0||wxPrepared===wxIdx){prepareWxFrame(nextWxInSeries(wxIdx));wxReadySince=now;}
    if(!map.isSourceLoaded(wxSrcId(wxPrepared))){
      // MapLibre no siempre marca las fuentes 'image' (blob: URL) como cargadas.
      // Tras 1.2 s forzamos el avance para que la animación NUNCA quede estática.
      if(!wxReadySince)wxReadySince=now;
      if(now-wxReadySince>=1200){
        var forced=wxPrepared;wxHold=0;wxWait=0;wxReadySince=0;
        showWxFrame(forced,true);prepareWxFrame(nextWxInSeries(forced));
        wxDeadline=Date.now()+2400;
      }
      return;
    }
    var next=wxPrepared;
    wxHold=0;wxWait=0;wxReadySince=0;showWxFrame(next,true);
    prepareWxFrame(nextWxInSeries(next));
    wxDeadline=Date.now()+2400;
  },120);
}

// Devuelve el visor a la última observación y detiene el bucle.
function showLatestObservation(){
  var observed=wxFrames.findLastIndex(function(f){return !f.nowcast;});
  if(observed>=0)scrubWx(observed);
}

function stepWx(d){scrubWx(wxIdx+d);}
function scrubWx(i){wxPlaying=false;syncPlayBtn();stopWxAnim();showWxFrame(i,false);}
''';
}

// nano_siata_wind_js.dart — Flujo de viento REAL animado (partículas que derivan con el viento).
// QUÉ HACE: Dibuja un campo de partículas en el canvas que avanza con la dirección FROM→TO y la
//           velocidad reales de cada estación (SIATA/IDEAM) o del viento de altura 700 hPa de respaldo.
// CÓMO FUNCIONA: Interpola el vector de viento por distancia inversa (IDW) en cada punto, advecta
//                partículas con estelas que se desvanecen, ~30 fps, y se detiene al arrastrar/ocultar
//                o con movimiento reducido. Presupuesto reducido en RAM baja (110 vs 260 partículas).
// POR QUÉ EXISTE: Antes las flechas estaban ancladas y solo pulsaban; ahora el viento se mueve de
//                verdad y refleja los datos reales, sin fugas ni lag (< 180 líneas).
library;

/// Genera el renderizador de flujo de partículas de viento real sobre MapLibre GL JS v5.
abstract final class NanoSiataWindJs {
  static String build() => r'''
var windActive=false,windStations=[],windFallback=null,windCanvas=null,windCtx=null;
var windRafId=null,windLastTs=0,windDragging=false,windParticles=[],windField=[];
var windReduced=window.matchMedia&&window.matchMedia('(prefers-reduced-motion: reduce)').matches;
var WIND_N=(typeof lowRam!=='undefined'&&lowRam)?90:190;

// Prepara el canvas 2D respetando el DPR (sin fugas: reusa el mismo contexto).
function initWindCanvas(){
  windCanvas=document.getElementById('wind-canvas');
  if(!windCanvas)return;
  windCtx=windCanvas.getContext('2d');
  resizeWindCanvas();
}
function resizeWindCanvas(){
  if(!windCanvas||!map)return;
  var dpr=(typeof lowRam!=='undefined'&&lowRam)?1:Math.min(window.devicePixelRatio||1,1.5);
  var w=map.getContainer().clientWidth||1,h=map.getContainer().clientHeight||1;
  windCanvas.width=Math.round(w*dpr);windCanvas.height=Math.round(h*dpr);
  if(windCtx)windCtx.setTransform(dpr,0,0,dpr,0,0);
  windParticles=[];
}
function stopWindPulse(){if(windRafId!=null){cancelAnimationFrame(windRafId);windRafId=null;}}
function stopWind(){
  stopWindPulse();
  if(windCtx&&windCanvas){
    var w=windCanvas.clientWidth||windCanvas.width,h=windCanvas.clientHeight||windCanvas.height;
    windCtx.clearRect(0,0,w,h);
  }
}
// Actualiza estaciones y respaldo; si el viento está activo, redibuja de inmediato.
function setWindData(stationsGeo,fallbackSpd,fallbackFromDeg){
  if(stationsGeo&&stationsGeo.features){
    windStations=[];
    var feats=stationsGeo.features;
    for(var i=0;i<feats.length;i++){
      var f=feats[i],pr=f.properties||{},co=(f.geometry&&f.geometry.coordinates)||[];
      if(co.length<2||pr.viento==null||pr.dir==null)continue;
      windStations.push({lon:co[0],lat:co[1],spd:Number(pr.viento),fromDeg:Number(pr.dir)});
    }
  }else if(stationsGeo===null&&typeof inAburra==='function'&&!inAburra(curLat,curLon)){
    windStations=[];
  }
  if(fallbackSpd!=null&&fallbackFromDeg!=null&&!isNaN(fallbackFromDeg)){
    windFallback={spd:Number(fallbackSpd),fromDeg:Number(fallbackFromDeg)};
  }
  windField=[];
  if(windActive)drawRealWindVectors();
}
// Proyecta a pantalla las estaciones visibles con su vector (dirección TO: fromDeg+180).
function buildWindField(){
  windField=[];
  if(!map)return;
  var w=windCanvas.clientWidth||400,h=windCanvas.clientHeight||400;
  for(var i=0;i<windStations.length;i++){
    var st=windStations[i],pt=map.project([st.lon,st.lat]);
    if(pt.x<-40||pt.x>w+40||pt.y<-40||pt.y>h+40)continue;
    var rad=((st.fromDeg+180)%360)*Math.PI/180;
    windField.push({x:pt.x,y:pt.y,ux:Math.sin(rad)*st.spd,uy:-Math.cos(rad)*st.spd});
  }
  if(windFallback&&hasFix){
    var up=map.project([curLon,curLat]);
    var r2=((windFallback.fromDeg+180)%360)*Math.PI/180;
    windField.push({x:up.x,y:up.y,ux:Math.sin(r2)*windFallback.spd,uy:-Math.cos(r2)*windFallback.spd});
  }
}
// Velocidad interpolada (distancia inversa) en un punto de pantalla.
function windAt(x,y){
  var ux=0,uy=0,sw=0;
  for(var i=0;i<windField.length;i++){
    var f=windField[i],dx=f.x-x,dy=f.y-y,w=1/(dx*dx+dy*dy+3000);
    ux+=f.ux*w;uy+=f.uy*w;sw+=w;
  }
  return sw?[ux/sw,uy/sw]:null;
}
// (Re)nace una partícula en una posición aleatoria del lienzo.
function seedParticle(p){
  var w=windCanvas.clientWidth||400,h=windCanvas.clientHeight||400;
  p.x=Math.random()*w;p.y=Math.random()*h;p.age=0;p.life=28+Math.random()*60;
  var f=windAt(p.x,p.y);p.ux=f?f[0]:0;p.uy=f?f[1]:0;
}
// Advecta las partículas y dibuja estelas; desvanece sin oscurecer el mapa.
function drawRealWindVectors(){
  if(!windCtx||!windCanvas||!windActive||windHistorical()||windDragging)return;
  var w=windCanvas.clientWidth||400,h=windCanvas.clientHeight||400;
  buildWindField();
  if(!windField.length){windCtx.clearRect(0,0,w,h);return;}
  windCtx.globalCompositeOperation='destination-out';
  windCtx.fillStyle='rgba(0,0,0,0.13)';windCtx.fillRect(0,0,w,h);
  windCtx.globalCompositeOperation='source-over';
  windCtx.lineCap='round';windCtx.lineWidth=1.5;
  while(windParticles.length<WIND_N){var np={x:0,y:0,age:0,life:0};seedParticle(np);windParticles.push(np);}
  for(var i=0;i<windParticles.length;i++){
    var p=windParticles[i];
    // Recalcula el vector solo cada 18 frames (el campo es cuasi-estático) → menos CPU.
    if(p.age>0&&p.age%18===0){var f=windAt(p.x,p.y);if(f){p.ux=f[0];p.uy=f[1];}}
    var spd=Math.sqrt(p.ux*p.ux+p.uy*p.uy);
    var nx=p.x+p.ux*0.055,ny=p.y+p.uy*0.055;
    windCtx.strokeStyle=spd>=20?'rgba(239,68,68,0.78)':(spd>=12?'rgba(245,158,11,0.78)':'rgba(56,189,248,0.82)');
    windCtx.beginPath();windCtx.moveTo(p.x,p.y);windCtx.lineTo(nx,ny);windCtx.stroke();
    p.x=nx;p.y=ny;p.age++;
    if(p.age>p.life||nx<-8||nx>w+8||ny<-8||ny>h+8)seedParticle(p);
  }
}
function windTick(ts){
  if(!windActive||windDragging||document.hidden||windReduced){windRafId=null;return;}
  if(ts-windLastTs>=42){windLastTs=ts;drawRealWindVectors();}
  windRafId=requestAnimationFrame(windTick);
}
function startWind(){
  stopWindPulse();
  if(!windActive||!map)return;
  drawRealWindVectors();
  if(!windReduced&&!windDragging&&!document.hidden){windLastTs=0;windRafId=requestAnimationFrame(windTick);}
}
function windHistorical(){return typeof window!=='undefined'&&window.wxHistorical===true;}
function syncWindPill(){
  var b=document.querySelector('.lyr-pill[data-layer="viento"]');
  if(b)b.classList.toggle('active',windActive);
}
function toggleWindLayer(on){
  windActive=!!on&&!windHistorical();
  if(!windActive){windParticles=[];stopWind();}
  syncWindPill();
  if(windActive){resizeWindCanvas();startWind();}
}
''';
}

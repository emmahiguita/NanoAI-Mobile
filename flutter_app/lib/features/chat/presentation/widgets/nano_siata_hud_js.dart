// nano_siata_hud_js.dart — Controles UI, timelapse real de cámaras y HUD claro en español.
// QUÉ HACE: Traduce lluvia, nubes, viento, humedad/aire y probabilidad a español entendible,
//           gestiona `#cam-card` con vídeo MP4 real + buffer timelapse de capturas + guía de colores.
// CÓMO FUNCIONA: Almacena capturas reales recientes en `camHist` (máx. 12 por cámara, máx. 4
//                cámaras) con soporte seguro sin CORS y libera Blob URLs/timers en `clearCamHist`.
// POR QUÉ EXISTE: Información clara de clima + vídeo/timelapse real en el visor (< 195 líneas).
library;

/// Genera el código JS del HUD comprensible y el visor multimedia de cámaras y satélite.
abstract final class NanoSiataHudJs {
  static String build() => r'''
function wmoLabel(c){
  if(c===0)return'Despejado';if(c<=2)return'Parcialmente nublado';if(c===3)return'Cielo cubierto';
  if(c===45||c===48)return'Niebla';if(c>=51&&c<=57)return'Llovizna';
  if(c>=61&&c<=67)return'Lluvia';if(c>=80&&c<=82)return'Chubascos';
  if(c>=95)return'Tormenta eléctrica';return'Clima actual';
}
function fmtTs(sec){var d=new Date(sec*1000);return String(d.getHours()).padStart(2,'0')+':'+String(d.getMinutes()).padStart(2,'0');}
function fmtCoords(lat,lon){return Math.abs(lat).toFixed(4)+'° '+(lat>=0?'N':'S')+', '+Math.abs(lon).toFixed(4)+'° '+(lon>=0?'E':'O');}
function moveCardinal(fromDeg){
  if(fromDeg==null||isNaN(fromDeg))return{dir:'',toDeg:null};
  var to=(Number(fromDeg)+180)%360,pts=['N','NE','E','SE','S','SO','O','NO'];
  return{dir:pts[Math.round(to/45)%8],toDeg:to};
}
function inAburra(lat,lon){return lat>=5.90&&lat<=6.55&&lon>=-75.85&&lon<=-75.15;}
function classifyStorm(w,m15){
  var nowMm=Number(w.precipitation||0),maxMm=nowMm,peakT='',maxCape=0,stormSoon=(w.weather_code>=95);
  if(m15&&m15.precipitation&&m15.time){
    for(var k=0;k<m15.precipitation.length;k++){
      var mm=Number(m15.precipitation[k]||0),cp=Number((m15.cape&&m15.cape[k])||0),wc=Number((m15.weather_code&&m15.weather_code[k])||0);
      if(cp>maxCape)maxCape=cp;if(wc>=95)stormSoon=true;
      if(mm>maxMm){maxMm=mm;peakT=(m15.time[k]||'').split('T')[1]||'';}
    }
  }
  var siataRain=inAburra(curLat,curLon)&&siataState?Number(siataState.maxRain15m||0):0;
  var streamAl=inAburra(curLat,curLon)&&siataState?Number(siataState.streamAlerts||0):0;
  var lbl='SIN LLUVIA',bg='#059669',fg='#FFFFFF';
  if(stormSoon||maxMm>=15||siataRain>=15||streamAl>0||(maxCape>=1500&&maxMm>=2)){lbl=streamAl>0?'ALERTA QUEBRADA':'TORMENTA';bg='#DC2626';fg='#FFFFFF';}
  else if(maxMm>=6||siataRain>=6){lbl='LLUVIA FUERTE';bg='#D97706';fg='#FFFFFF';}
  else if(maxMm>=2||siataRain>=2){lbl='MODERADA';bg='#2563EB';fg='#FFFFFF';}
  else if(maxMm>=0.1||siataRain>=0.1){lbl='LLUVIA LEVE ZONA';bg='#0284C7';fg='#FFFFFF';}
  return{nowMm:nowMm,maxMm:maxMm,peakT:peakT,maxCape:maxCape,stormSoon:stormSoon,siataRain:siataRain,streamAl:streamAl,lbl:lbl,bg:bg,fg:fg};
}
function renderHud(w,m15,air){
  var cond=w?wmoLabel(w.weather_code):'Sensor local',st=classifyStorm(w||{},m15),mv=moveCardinal(w?w.wind_direction_10m:null);
  var sevEl=document.getElementById('hud-sev');
  if(sevEl){sevEl.textContent=st.lbl;sevEl.style.background=st.bg;sevEl.style.color=st.fg;}
  var local=inAburra(curLat,curLon)?siataState:null;
  var temp=local&&local.nearestTempC!=null?Math.round(local.nearestTempC):Math.round((w&&w.temperature_2m)||0);
  var hum=local&&local.nearestHumidity!=null?Math.round(local.nearestHumidity):(w&&w.relative_humidity_2m!=null?Math.round(w.relative_humidity_2m):null);
  var wind=local&&local.nearestWindKmh!=null?Math.round(local.nearestWindKmh):Math.round((w&&w.wind_speed_10m)||0);
  var cldPct=(w&&w.cloud_cover!=null)?Math.round(w.cloud_cover):null;
  var an=local&&local.analysis?local.analysis:null;
  var miniEl=document.getElementById('hud-mini');
  if(miniEl)miniEl.textContent=cond+' · '+temp+'°C'+(an?' · Prob. '+an.probabilityPct+'%':(cldPct!=null?' · Nubes '+cldPct+'%':''));
  document.getElementById('hud-metrics').textContent=cond+' · '+temp+'°C'+(cldPct!=null?' · Nubes '+cldPct+'%':'')+(local&&local.wrf&&local.wrf.zoneName?' · '+local.wrf.zoneName:'');
  var rainTxt=st.siataRain>=0.1?(st.siataRain.toFixed(1)+' mm/15m'):(st.nowMm>=0.1?(st.nowMm.toFixed(1)+' mm/h ahora'):(st.maxMm>=0.1?(st.maxMm.toFixed(1)+' mm a las '+(st.peakT||'pronto')):'0.0 mm (seco)'));
  var windTxt=wind+' km/h'+(mv.dir?' → '+mv.dir:'')+(w&&w.wind_gusts_10m?' (ráf. '+Math.round(w.wind_gusts_10m)+')':'');
  var stTxt=local?(st.streamAl>0?(st.streamAl+' quebrada(s) en alerta'):'Quebradas normales'):(st.stormSoon?'Tormenta cercana':(cldPct!=null?'Nubes '+cldPct+'%':'Estable'));
  var airTxt=(local&&local.nearestPm25!=null)?(local.nearestPm25<=12?'Aire bueno':'PM2.5 '+local.nearestPm25.toFixed(0)):(air!=null?(air<=50?'Aire bueno':'AQI '+Math.round(air)):'--');
  document.getElementById('hud-c1').innerHTML='<b>Lluvia:</b> '+rainTxt;
  document.getElementById('hud-c2').innerHTML='<b>Viento:</b> '+windTxt;
  document.getElementById('hud-c3').innerHTML='<b>Estado:</b> '+stTxt;
  document.getElementById('hud-c4').innerHTML='<b>Humedad:</b> '+(hum!=null?hum+'% · ':'')+airTxt;
  var ce=document.getElementById('hud-coords');
  if(ce)ce.textContent=fmtCoords(curLat,curLon)+(curAcc!=null?' · ±'+curAcc+' m':'');
  var etaEl=document.getElementById('hud-eta');
  var eta=local&&local.rainEta?local.rainEta:null;
  if(etaEl){
    var pref=an?('Prob. '+an.probabilityPct+'% ('+an.probabilityLevel+') · '):'';
    if(eta&&eta.trajectorySummary&&eta.status==='approaching'){etaEl.textContent=pref+eta.trajectorySummary;etaEl.style.display='block';}
    else if(eta&&eta.summary){etaEl.textContent=pref+eta.summary+(eta.trajectorySummary&&eta.status!=='clear'?' · '+eta.trajectorySummary:'');etaEl.style.display='block';}
    else if(m15&&m15.precipitation){
      var firstMin=0;
      for(var mi=0;mi<m15.precipitation.length;mi++){if(Number(m15.precipitation[mi]||0)>=0.1){firstMin=mi===0?10:mi*15;break;}}
      etaEl.textContent=pref+(firstMin>0?('Lluvia prevista en ~'+firstMin+' min'):'Sin lluvia en las próximas 3 h');
      etaEl.style.display='block';
    }else{etaEl.style.display='none';}
  }
  document.getElementById('hud-sub').textContent=(an&&an.cloudSystem)?an.cloudSystem:((local?'SIATA en vivo + ':'')+'Open-Meteo + Satélite IR');
}
function syncDialogChrome(){
  var rb=document.getElementById('radar-bar');if(!rb)return;
  var ids=['cam-card','vid-hub','legend-card'];
  var open=ids.some(function(id){var e=document.getElementById(id);return e&&e.style.display==='block';});
  rb.style.visibility=open?'hidden':'visible';
  rb.style.pointerEvents=open?'none':'auto';
}
function closeOtherDialogs(keepId){
  ['cam-card','vid-hub','legend-card'].forEach(function(id){
    if(id===keepId)return;
    var e=document.getElementById(id);if(e)e.style.display='none';
  });
  var lbtn=document.getElementById('legend-btn');if(lbtn&&keepId!=='legend-card')lbtn.classList.remove('active');
  if(keepId!=='cam-card'){
    if(typeof stopCamRefresh==='function')stopCamRefresh();
    if(typeof stopCamVideo==='function')stopCamVideo();
    if(typeof shownCamera!=='undefined')shownCamera=null;
  }
  syncDialogChrome();
}
function bindHudControls(){
  document.getElementById('radar-prev').onclick=function(){stepWx(-1);};
  document.getElementById('radar-next').onclick=function(){stepWx(1);};
  document.getElementById('radar-play').onclick=function(){wxPlaying=!wxPlaying;syncPlayBtn();if(wxPlaying)startWxAnim(false);else stopWxAnim();};
  document.getElementById('radar-current').onclick=showLatestObservation;
  var sc=document.getElementById('radar-scrub');if(sc)sc.oninput=function(){scrubWx(Number(this.value));};
  var rb=document.getElementById('radar-bar'),rMin=document.getElementById('radar-min');
  if(rb&&rMin)rMin.onclick=function(){var m=rb.classList.toggle('mini');rMin.textContent=m?'▸':'▾';};
  var hud=document.getElementById('hud'),ht=document.getElementById('hud-toggle'),hh=document.getElementById('hud-hide'),hTitle=document.getElementById('hud-title');
  function syncHudHideIcon(){if(!hud||!hh)return;var hid=hud.classList.contains('hud-hidden');hh.textContent=hid?'▴':'―';hh.setAttribute('aria-label',hid?'Mostrar panel':'Ocultar panel');}
  function toggleHud(){if(!hud||!ht)return;if(hud.classList.contains('hud-hidden')){hud.classList.remove('hud-hidden');syncHudHideIcon();return;}var c=hud.classList.toggle('collapsed');ht.textContent=c?'▴':'▾';ht.setAttribute('aria-label',c?'Expandir panel':'Contraer panel');}
  if(ht)ht.onclick=toggleHud;if(hTitle)hTitle.onclick=toggleHud;
  if(hh)hh.onclick=function(e){e.stopPropagation();if(!hud)return;hud.classList.toggle('hud-hidden');syncHudHideIcon();};
  var leg=document.getElementById('legend-card'),lbtn=document.getElementById('legend-btn');
  function syncLegBtn(on){if(lbtn)lbtn.classList.toggle('active',!!on);}
  if(lbtn)lbtn.onclick=function(){if(!leg)return;var next=leg.style.display!=='block';if(next)closeOtherDialogs('legend-card');leg.style.display=next?'block':'none';syncLegBtn(next);syncDialogChrome();};
  document.getElementById('legend-close').onclick=function(){if(leg)leg.style.display='none';syncLegBtn(false);syncDialogChrome();};
  bindCameraControls();
  document.querySelectorAll('.lyr-pill[data-layer]').forEach(function(btn){btn.onclick=function(){handleLayerPill(this);};});
}
// La tarjeta muestra clima actual; si el mapa está en histórico, se declara explícitamente.
function syncDataMode(){
  var el=document.getElementById('hud-sub');
  if(!el)return;
  el.textContent=window.wxHistorical?'Datos actuales · mapa histórico':'SIATA en vivo + Open-Meteo';
}
// Vista libre: la tarjeta sigue a la ubicación seleccionada; si el usuario panea, ofrece centrar.
var freeViewEl=null;
function ensureFreeView(){
  if(freeViewEl)return;
  var host=document.getElementById('map');
  if(!host)return;
  freeViewEl=document.createElement('button');
  freeViewEl.id='map-freeview';
  freeViewEl.type='button';
  freeViewEl.textContent='Vista libre · Centrar';
  freeViewEl.style.cssText='position:absolute;left:50%;transform:translateX(-50%);bottom:118px;z-index:40;display:none;border:1px solid rgba(255,255,255,.35);background:rgba(15,23,42,.92);color:#F8FAFC;border-radius:999px;padding:6px 12px;font:700 11px Inter,system-ui,sans-serif;cursor:pointer;box-shadow:0 6px 18px rgba(0,0,0,.38)';
  freeViewEl.onclick=function(){
    if(curLat==null||curLon==null)return;
    hideFreeView();
    map.flyTo({center:[curLon,curLat],zoom:Math.max(map.getZoom(),10.6),pitch:0,bearing:0,duration:650});
  };
  if(window.getComputedStyle(host).position==='static')host.style.position='relative';
  host.appendChild(freeViewEl);
}
function hideFreeView(){if(freeViewEl)freeViewEl.style.display='none';}
function updateFreeView(){
  ensureFreeView();
  if(!freeViewEl)return;
  if(!hasFix||curLat==null||curLon==null){freeViewEl.style.display='none';return;}
  try{
    var p=map.project([curLon,curLat]),c=map.getContainer();
    var dx=p.x-c.clientWidth/2,dy=p.y-c.clientHeight/2;
    freeViewEl.style.display=(dx*dx+dy*dy>28*28)?'block':'none';
  }catch(_){freeViewEl.style.display='none';}
}
// MapLibre emite movimiento también durante zoom; cada registro recibe un evento.
map.on('movestart',hideFreeView);
map.on('moveend',updateFreeView);
map.on('click',hideFreeView);
map.once('load',updateFreeView);
updateFreeView();
syncDataMode();
''';
}

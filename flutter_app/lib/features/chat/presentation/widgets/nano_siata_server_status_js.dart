// nano_siata_server_status_js.dart — Monitor en vivo del estado de servidores meteorológicos y cámaras.
// QUÉ HACE: Verifica en tiempo real si los servidores públicos (SIATA, SIMM Medellín, SGC Colombia,
//           NOAA Nubes y RainViewer) están en línea o caídos y lo muestra con indicadores claros.
// CÓMO FUNCIONA: Usa sondas ligeras (Image decode para dominios sin CORS y fetch con AbortController
//                para APIs JSON), caché de 30 s y timeout de 4.5 s para no bloquear la interfaz.
// POR QUÉ EXISTE: Permite al usuario saber de inmediato si una cámara no carga por caída del servidor
//                 oficial (ej. SIMM Medellín) y qué fuentes alternativas sí operan (< 100 líneas).
library;

/// Genera el monitor JS de disponibilidad de servidores dentro del panel `#vid-hub` (`Fuentes`).
abstract final class NanoSiataServerStatusJs {
  static String build() => r'''
var srvStatusTs=0,srvStatusBusy=false;

function probeImgServer(url,ms){
  return new Promise(function(resolve){
    var t0=Date.now(),img=new Image(),done=false;
    function end(ok){
      if(done)return;done=true;clearTimeout(tm);img.onload=img.onerror=null;
      if(!ok)img.removeAttribute('src');
      resolve({ok:ok,ms:Date.now()-t0});
    }
    var tm=setTimeout(function(){end(false);},ms);
    img.onload=function(){end(img.naturalWidth>0);};
    img.onerror=function(){end(false);};
    img.src=url+(url.indexOf('?')>=0?'&':'?')+'t='+t0;
  });
}

function probeJsonServer(url,ms){
  var t0=Date.now(),ac=typeof AbortController!=='undefined'?new AbortController():null;
  var tm=setTimeout(function(){if(ac)try{ac.abort();}catch(_){}},ms);
  return fetch(url,ac?{signal:ac.signal,cache:'no-store'}:{cache:'no-store'})
    .then(function(r){clearTimeout(tm);return{ok:r.ok,ms:Date.now()-t0};})
    .catch(function(){clearTimeout(tm);return{ok:false,ms:Date.now()-t0};});
}

function renderServerRows(box,rows){
  box.replaceChildren();
  var head=document.createElement('div');
  head.style.cssText='display:flex;align-items:center;justify-content:space-between;margin:6px 0 4px;font-size:11px;font-weight:700;opacity:.9';
  var lbl=document.createElement('span');lbl.textContent='Estado de servidores en vivo';
  var btn=document.createElement('button');btn.type='button';btn.textContent='Reprobar';
  btn.style.cssText='font-size:10px;padding:2px 8px;border-radius:99px;border:1px solid rgba(255,255,255,.22);background:rgba(255,255,255,.08);color:inherit';
  btn.onclick=function(){checkWeatherServerStatus(true);};
  head.appendChild(lbl);head.appendChild(btn);box.appendChild(head);
  rows.forEach(function(r){
    var row=document.createElement('div');
    row.style.cssText='display:flex;align-items:center;justify-content:space-between;font-size:11px;padding:3px 6px;border-radius:6px;background:rgba(255,255,255,.05);margin-bottom:3px';
    var name=document.createElement('span');name.textContent=r.name;
    var st=document.createElement('span');
    var color=r.state==='ok'?'#34d399':(r.state==='down'?'#f87171':'#fbbf24');
    var txt=r.state==='ok'?'● En línea ('+r.ms+' ms)':(r.state==='down'?'● Caído / sin respuesta':'● Verificando…');
    st.style.cssText='font-weight:600;color:'+color;st.textContent=txt;
    row.appendChild(name);row.appendChild(st);box.appendChild(row);
  });
}

function checkWeatherServerStatus(force){
  var box=document.getElementById('srv-status');if(!box)return;
  if(srvStatusBusy)return;
  if(!force&&srvStatusTs&&(Date.now()-srvStatusTs)<30000)return;
  srvStatusBusy=true;
  var targets=[
    {name:'SIATA (Radar y Ambiental)',kind:'img',url:'https://siata.gov.co/ultimasFotosCamaras/ultimacam_nivel_rio_acevedo.jpg'},
    {name:'SIMM Medellín (Viales)',kind:'img',url:'https://www.medellin.gov.co/SIMM/camaras-cctv/imagen2.jpg'},
    {name:'SGC Colombia (Parques/Volcanes)',kind:'img',url:'https://amenazas.sgc.gov.co/ovsm/camip-guali/vnr01-2.jpg'},
    {name:'NOAA Satélite (Nubes)',kind:'json',url:'https://satellitemaps.nesdis.noaa.gov/arcgis/rest/services/MERGEDGC_Last_24hr/ImageServer?f=json'},
    {name:'RainViewer (Lluvia Global)',kind:'json',url:'https://api.rainviewer.com/public/weather-maps.json'}
  ];
  var state=targets.map(function(t){return{name:t.name,state:'wait',ms:0};});
  renderServerRows(box,state);
  Promise.all(targets.map(function(t,i){
    var p=t.kind==='img'?probeImgServer(t.url,4500):probeJsonServer(t.url,4500);
    return p.then(function(res){
      state[i]={name:t.name,state:res.ok?'ok':'down',ms:res.ms};
      renderServerRows(box,state);
    });
  })).then(function(){srvStatusBusy=false;srvStatusTs=Date.now();});
}
''';
}

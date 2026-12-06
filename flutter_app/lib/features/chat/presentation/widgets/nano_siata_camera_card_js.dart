/// Conecta los marcadores y el botón del radar con las cámaras del proveedor.
abstract final class NanoSiataCameraCardJs {
  /// Mantiene una selección explícita aunque el catálogo o el pronóstico se renueven.
  static String build() => r'''
var cameraCatalog=[], defaultCamera=null, shownCamera=null, camLocCache={};

// Una cámara puede tener solo vídeo; se conserva el enlace disponible como identificador.
// Las cámaras oficiales sin foto pública usan sus coordenadas como clave estable.
function cameraKey(c){return c&&(c.url||c.videoUrl||(c.lat!=null&&c.lon!=null?'p:'+Number(c.lat).toFixed(5)+','+Number(c.lon).toFixed(5):''));}

// El selector usa nodos de texto para los nombres entregados por terceros.
function fillCameraPicker(cam){
  var picker=document.getElementById('cam-picker');
  var items=cameraCatalog.slice();
  if(cam&&!items.some(function(c){return cameraKey(c)===cameraKey(cam);}))items.unshift(cam);
  picker.replaceChildren();
  items.forEach(function(c){
    var opt=document.createElement('option');opt.value=cameraKey(c);
    opt.textContent=(c.source||'SIATA')+' · '+(c.name||'Cámara');
    opt.selected=cameraKey(c)===cameraKey(cam);
    picker.appendChild(opt);
  });
  picker.hidden=items.length<2;
}

// Prefiere la cámara meteorológica identificada por SIATA para este punto.
function setCameraCatalog(cams,recommended){
  cameraCatalog=(Array.isArray(cams)?cams:[]).filter(cameraKey);
  if(cameraKey(recommended)){
    var match=cameraCatalog.find(function(c){return cameraKey(c)===cameraKey(recommended);});
    defaultCamera=Object.assign({source:'SIATA'},match||{},recommended);
    if(!match)cameraCatalog.unshift(defaultCamera);
  }else defaultCamera=cameraCatalog[0]||null;
  var btn=document.getElementById('cam-btn');
  btn.style.display=defaultCamera?'inline-block':'none';
  btn.textContent=cameraCatalog.length+(cameraCatalog.length===1?' cámara':' cámaras');
  if(shownCamera&&!document.getElementById('cam-picker').hidden)fillCameraPicker(shownCamera);
}

// Muestra metadatos técnicos concisos sin repetir la ubicación ya mostrada en `#cam-loc`.
function cameraDescription(cam){
  var parts=[cam.source,cam.lensLabel];
  // Ficha técnica de cámaras sin fotografía (fotodetección/ARS): estado y límite.
  if(cam.detail)parts.push(cam.detail);
  if(typeof cam.ageMinutes==='number'&&cam.ageMinutes>=0)
    parts.push('Hace '+cam.ageMinutes+' min');
  if(cam.visualAnalysis)parts.push(cam.visualAnalysis);
  return parts.filter(Boolean).join(' · ');
}

function setCamMinimized(min){
  var card=document.getElementById('cam-card'),btn=document.getElementById('cam-min'),fBtn=document.getElementById('cam-full');
  if(!card)return;
  if(min)card.classList.remove('fullscreen');
  var m=card.classList.toggle('minimized',!!min);
  if(btn){btn.textContent=m?'▢':'―';btn.setAttribute('aria-label',m?'Mostrar cámara':'Ocultar cámara');}
  if(fBtn&&!card.classList.contains('fullscreen')){fBtn.textContent='⤢';fBtn.setAttribute('aria-label','Ampliar foto');}
}

// Arma ubicación limpia (barrio, sector, dirección, distancia y coordenadas) con caché OSM.
function resolveCameraLocation(cam){
  var el=document.getElementById('cam-loc');if(!el)return;
  var lat=Number(cam.lat),lon=Number(cam.lon),hasLL=Number.isFinite(lat)&&Number.isFinite(lon);
  var dist=(cam.distanceKm!=null&&cam.bearingCardinal)?('a '+cam.distanceKm+' km al '+cam.bearingCardinal):'';
  var coords=hasLL?(lat.toFixed(4)+', '+lon.toFixed(4)):'';
  function paint(extra){
    if(shownCamera!==cam)return;
    var locParts=[];
    if(extra)locParts.push(extra);
    if(cam.barrio&&(!extra||extra.indexOf(cam.barrio)<0))locParts.push(cam.barrio);
    if(cam.address&&(!extra||extra.indexOf(cam.address)<0))locParts.push(cam.address);
    var row=[locParts.join(' · '),dist,coords].filter(Boolean).join(' · ');
    el.textContent=row;el.style.display=row?'block':'none';
  }
  paint(camLocCache[hasLL?(lat.toFixed(4)+','+lon.toFixed(4)):'']||'');
  if(!hasLL)return;
  var k=lat.toFixed(4)+','+lon.toFixed(4);
  if(camLocCache[k])return;
  fetch('https://nominatim.openstreetmap.org/reverse?format=json&lat='+lat+'&lon='+lon+'&zoom=16&accept-language=es')
    .then(function(r){return r.ok?r.json():null;}).then(function(d){
      if(!d||!d.address)return;
      var a=d.address;
      var txt=[a.neighbourhood||a.quarter||a.suburb,a.city_district,a.city||a.town||a.municipality].filter(function(v,i,arr){return v&&arr.indexOf(v)===i;}).slice(0,3).join(', ');
      if(txt){camLocCache[k]=txt;paint(txt);}
    }).catch(function(){});
}

// Abre siempre la cámara elegida y usa su propia foto si falla su vídeo.
function openCameraModal(cam){
  if(!cameraKey(cam))return;
  if(typeof closeOtherDialogs==='function')closeOtherDialogs('cam-card');
  stopCamRefresh();shownCamera=cam;setCamMinimized(false);
  var card=document.getElementById('cam-card'),title=document.getElementById('cam-title');
  var meta=document.getElementById('cam-meta'),desc=cameraDescription(cam);
  var fly=document.getElementById('cam-fly');
  if(fly)fly.style.display=(Number.isFinite(Number(cam.lat))&&Number.isFinite(Number(cam.lon)))?'inline-flex':'none';
  document.getElementById('vid-hub').style.display='none';
  document.getElementById('cam-ctrls').style.display='none';
  document.getElementById('cam-img').style.display='none';
  var mw=document.getElementById('cam-media-wrap');if(mw)mw.style.display='none';
  if(typeof resetCamZoom==='function')resetCamZoom();
  if(card)card.classList.remove('fullscreen');
  fillCameraPicker(cam);resolveCameraLocation(cam);card.style.display='block';
  if(typeof syncDialogChrome==='function')syncDialogChrome();
  function showPhoto(failed){
    if(shownCamera!==cam)return;
    if(failed)stopCamVideo();
    if(!cam.url){title.textContent=cam.name||'Cámara';meta.textContent=cameraDescription(cam)||'Sin fotografía pública';return;}
    title.textContent=cam.name||'Cámara';
    startPhoto(cam.url,[failed?'Vídeo no disponible':null,desc].filter(Boolean).join(' · '));
  }
  if(cam.videoUrl){
    title.textContent=cam.name||'Vídeo en vivo';meta.textContent=desc;
    playCamVideo(cam.videoUrl,function(){showPhoto(true);});
  }else showPhoto(false);
}

// Vincula selector, minimizar PiP, centrar en mapa y cierre seguro.
function bindCameraControls(){
  document.getElementById('cam-btn').onclick=function(){openCameraModal(defaultCamera);};
  document.getElementById('cam-picker').onchange=function(){
    var key=this.value;
    var cam=cameraCatalog.find(function(c){return cameraKey(c)===key;});
    if(cam)openCameraModal(cam);
  };
  var card=document.getElementById('cam-card'),minBtn=document.getElementById('cam-min'),flyBtn=document.getElementById('cam-fly');
  if(minBtn)minBtn.onclick=function(){setCamMinimized(!card.classList.contains('minimized'));};
  if(flyBtn)flyBtn.onclick=function(){
    if(!shownCamera||!map)return;
    var la=Number(shownCamera.lat),lo=Number(shownCamera.lon);
    if(!Number.isFinite(la)||!Number.isFinite(lo))return;
    setCamMinimized(true);
    map.flyTo({center:[lo,la],zoom:15.2,pitch:0,bearing:0,duration:520});
  };
  if(card)card.onclick=function(e){if(card.classList.contains('minimized')&&!e.target.closest('button'))setCamMinimized(false);};
  if(typeof bindCamPhotoZoom==='function')bindCamPhotoZoom();
  document.getElementById('cam-tl').onclick=toggleCamTimelapse;
  document.getElementById('cam-ref').onclick=function(){stopCamTl();loadCamPhoto();};
  document.getElementById('cam-close').onclick=function(){
    shownCamera=null;stopCamRefresh();if(typeof resetCamZoom==='function')resetCamZoom();
    card.classList.remove('fullscreen');setCamMinimized(false);card.style.display='none';
    if(typeof syncDialogChrome==='function')syncDialogChrome();
  };
}
window.nanoMergeCameras=function(cams){
  if(!Array.isArray(cams)||!cams.length)return;
  var seen={},merged=[];
  (cameraCatalog||[]).concat(cams).forEach(function(c){
    var k=c&&(c.url||c.videoUrl);
    if(!k||seen[k])return;
    seen[k]=1;merged.push(c);
  });
  setCameraCatalog(merged,defaultCamera);
  if(map&&map.getSource('gmaps-road'))syncCameraMarkers(cameraCatalog);
};
// Fotodetección SDM Bogotá: ubicaciones oficiales, sin imagen en vivo.
var fotoDetLoaded=false;
function escFoto(v){return String(v==null?'':v).replace(/[&<>"']/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c];});}
function loadBogotaFotodeteccion(){
  if(fotoDetLoaded||!map)return;
  fotoDetLoaded=true;
  var u='https://sig.simur.gov.co/arcgis/rest/services/DatosAbiertos/CamarasSalvavidas/FeatureServer/0/query?where=1%3D1&outFields=DIRECCION_FOTODETECCION,TIPO_CAMARA,ESTADO_PUNTO,CORREDOR&outSR=4326&f=geojson';
  fetch(u).then(function(r){if(!r.ok)throw new Error(r.status);return r.json();}).then(function(gj){
    if(!map||!gj||!gj.features)return;
    map.addSource('nano-fotodeteccion',{type:'geojson',data:gj});
    map.addLayer({id:'nano-fotodeteccion-dots',type:'circle',source:'nano-fotodeteccion',minzoom:10,layout:{visibility:camsVisible?'visible':'none'},
      paint:{'circle-radius':4.5,'circle-color':'#F59E0B','circle-stroke-width':1,'circle-stroke-color':'#0F172A','circle-opacity':0.92}});
    map.on('click','nano-fotodeteccion-dots',function(e){
      var p=e.features[0].properties||{};
      new maplibregl.Popup({closeButton:true,offset:8}).setLngLat(e.lngLat)
        .setHTML('<b>Fotodetección SDM</b><br>'+escFoto(p.DIRECCION_FOTODETECCION)+'<br>'+escFoto(p.TIPO_CAMARA)+' · '+escFoto(p.ESTADO_PUNTO)+'<br><a href="https://www.movilidadbogota.gov.co/sitio/camaras-salvavidas-bogota-ubicacion-e-infracciones" target="_blank" rel="noopener">Ficha oficial</a><br><small>SDM · CC BY 4.0</small>')
        .addTo(map);
    });
    map.on('mouseenter','nano-fotodeteccion-dots',function(){map.getCanvas().style.cursor='pointer';});
    map.on('mouseleave','nano-fotodeteccion-dots',function(){map.getCanvas().style.cursor='';});
  }).catch(function(){});
}
if(map.loaded())loadBogotaFotodeteccion();else map.once('load',loadBogotaFotodeteccion);
''';
}

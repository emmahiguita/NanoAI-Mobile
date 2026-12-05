// nano_siata_stations_js.dart — Capas GPU SIATA: pluviómetros + badges HiDPI de cámaras.
// QUÉ HACE: Dibuja lluvia medida en puntos (mm/15m) y badges GPU nítidos (`CAM`, `NIV`,
//           `VÍA`, `VID`) con decluttering automático para identificar cada cámara al instante.
// CÓMO FUNCIONA: Genera sprites RGBA (`pixelRatio: 2`) con `map.addImage` sin requerir `glyphs`,
//                aplica `icon-allow-overlap: false` + `symbol-sort-key` y abre `#cam-card`.
// POR QUÉ EXISTE: Máxima legibilidad visual y fluidez GPU con 165+ cámaras (< 165 líneas).
library;

/// Genera las capas reales de lluvia y badges GPU de cámaras sobre MapLibre GL JS v5.
abstract final class NanoSiataStationsJs {
  static String build() => r'''
var siataState=null,rainClickBound=false,camClickBound=false,camImgsReady=false,camsVisible=true,lastCamClickTs=0,lastCamFc=emptyFc();

function emptyFc(){return{type:'FeatureCollection',features:[]};}

function makeCamBadge(label,accent,isVid){
  var w=74,h=32,r=14,cv=document.createElement('canvas');
  cv.width=w;cv.height=h;
  var ctx=cv.getContext('2d');
  ctx.fillStyle='rgba(15,23,42,0.92)';
  ctx.beginPath();
  ctx.moveTo(r+2,2);ctx.lineTo(w-r-2,2);ctx.quadraticCurveTo(w-2,2,w-2,r+2);
  ctx.lineTo(w-2,h-r-2);ctx.quadraticCurveTo(w-2,h-2,w-r-2,h-2);
  ctx.lineTo(r+2,h-2);ctx.quadraticCurveTo(2,h-2,2,h-r-2);
  ctx.lineTo(2,r+2);ctx.quadraticCurveTo(2,2,r+2,2);ctx.closePath();
  ctx.fill();
  ctx.strokeStyle=accent;ctx.lineWidth=2.4;ctx.stroke();
  ctx.fillStyle=accent;
  if(isVid){
    ctx.beginPath();ctx.moveTo(12,11);ctx.lineTo(12,21);ctx.lineTo(21,16);ctx.closePath();ctx.fill();
  }else{
    ctx.beginPath();ctx.arc(16,16,4.0,0,Math.PI*2);ctx.fill();
  }
  ctx.fillStyle='#F8FAFC';ctx.font='800 14.5px -apple-system,BlinkMacSystemFont,"Inter",sans-serif';
  ctx.textBaseline='middle';ctx.fillText(label,25,17);
  return ctx.getImageData(0,0,w,h);
}

function ensureCamBadgeImages(){
  if(!map||camImgsReady)return;
  camImgsReady=true;
  var specs=[
    ['pin-cam','CAM','#38BDF8',false],
    ['pin-niv','NIV','#10B981',false],
    ['pin-via','VÍA','#F59E0B',false],
    ['pin-vid','VID','#A855F7',true]
  ];
  specs.forEach(function(s){
    if(!map.hasImage(s[0]))map.addImage(s[0],makeCamBadge(s[1],s[2],s[3]),{pixelRatio:2});
  });
}

function camPrio(kind){
  if(kind==='video')return 1;
  if(kind==='cielo'||kind==='fisheye'||kind==='capa_limite')return 2;
  if(kind==='nivel'||kind==='deprimido')return 3;
  return 4;
}

function buildCameraFc(cams){
  var feats=[];
  if(!cams||!cams.length)return emptyFc();
  for(var i=0;i<cams.length;i++){
    var c=cams[i];
    if(c.lat==null||c.lon==null)continue;
    var k=c.kind||'cielo';
    feats.push({
      type:'Feature',
      geometry:{type:'Point',coordinates:[Number(c.lon),Number(c.lat)]},
      properties:{
        name:c.name||'Cámara',barrio:c.barrio||'',address:c.address||'',
        url:c.url||'',videoUrl:c.videoUrl||'',
        kind:k,prio:camPrio(k),source:c.source||'SIATA',lensLabel:c.lensLabel||'',
        bearingCardinal:c.bearingCardinal||'',distanceKm:c.distanceKm,
        ageMinutes:c.ageMinutes,lat:Number(c.lat),lon:Number(c.lon)
      }
    });
  }
  return{type:'FeatureCollection',features:feats};
}

function syncCameraMarkers(cams){
  lastCamFc=buildCameraFc(cams);
  if(!map)return;
  ensureCamBadgeImages();
  var src=map.getSource('nano-cameras');
  if(src){src.setData(lastCamFc);if(map.getLayer('nano-cam-points'))map.moveLayer('nano-cam-points');return;}
  map.addSource('nano-cameras',{type:'geojson',data:lastCamFc});
  map.addLayer({
    id:'nano-cam-points',type:'symbol',source:'nano-cameras',
    layout:{
      visibility:camsVisible?'visible':'none',
      'icon-image':['match',['get','kind'],'nivel','pin-niv','deprimido','pin-niv','video','pin-vid','simm','pin-via','pin-cam'],
      'icon-size':['interpolate',['linear'],['zoom'],9,0.72,12,0.86,15,0.96],
      'icon-allow-overlap':false,'icon-ignore-placement':false,'icon-padding':6,
      'symbol-sort-key':['get','prio']
    }
  });
  if(!camClickBound){
    camClickBound=true;
    map.on('click','nano-cam-points',function(e){
      lastCamClickTs=Date.now();
      if(!e.features||!e.features.length)return;
      var p=e.features[0].properties||{};
      if(typeof openCameraModal==='function'){
        openCameraModal({
          url:p.url,videoUrl:p.videoUrl||'',name:p.name,source:p.source||'',
          barrio:p.barrio||'',address:p.address||'',
          ageMinutes:p.ageMinutes,distanceKm:p.distanceKm,
          bearingCardinal:p.bearingCardinal,lensLabel:p.lensLabel,
          lat:p.lat!=null&&!isNaN(Number(p.lat))?Number(p.lat):null,
          lon:p.lon!=null&&!isNaN(Number(p.lon))?Number(p.lon):null
        });
      }
    });
  }
}

// Sincroniza el botón de cámaras con SIATA y las capas oficiales de Bogotá/Cali.
function toggleCamerasLayer(on){
  camsVisible=!!on;
  ['nano-cam-points','nano-fotodeteccion-dots','nano-cali-fotodeteccion-dots'].forEach(function(id){
    if(map&&map.getLayer(id))map.setLayoutProperty(id,'visibility',camsVisible?'visible':'none');
  });
}

function ensureSiataSources(){
  if(!map)return;
  var d=siataState||{};
  var src=map.getSource('siata-pluvios');
  // Indexa la hora colombiana de cada medición para filtrar por el cuadro del mapa.
  var data=d.pluvios||emptyFc();
  data.features.forEach(function(f){if(f.properties)f.properties.observedAt=siataFrameEpoch(f.properties.fecha);});
  if(src)src.setData(data);
  else map.addSource('siata-pluvios',{type:'geojson',data:data});

  if(!map.getLayer('siata-rain-dots')){
    map.addLayer({
      id:'siata-rain-dots',type:'circle',source:'siata-pluvios',
      filter:['>=',['coalesce',['get','rain15m'],0],0.1],
      layout:{visibility:wxMode==='radar'?'visible':'none'},
      paint:{
        'circle-radius':['interpolate',['linear'],['coalesce',['get','rain15m'],0],0.1,4.5,3,6.5,10,9],
        'circle-color':['interpolate',['linear'],['coalesce',['get','rain15m'],0],0.1,'#22C55E',2,'#EAB308',6,'#F97316',15,'#EF4444'],
        'circle-stroke-color':'#FFFFFF','circle-stroke-width':1.5,'circle-opacity':0.92
      }
    });
  }
  if(!rainClickBound){
    rainClickBound=true;
    map.on('click','siata-rain-dots',function(e){
      if(!e.features||!e.features.length)return;
      var p=e.features[0].properties||{};
      var sub=document.getElementById('hud-sub');
      if(sub)sub.textContent='Pluviómetro SIATA: '+(p.nombre||'Estación')+' · '+Number(p.rain15m||0).toFixed(1)+' mm/15m';
    });
  }
  syncCameraMarkers(d.cameras||[]);
  syncSiataVisibility();
}

// Los acumulados de 15 minutos solo acompañan una observación reciente compatible.
function syncSiataVisibility(){
  if(!map)return;
  var f=wxFrames[wxIdx],age=f?Date.now()/1000-f.time:Infinity;
  var active=wxMode==='radar'&&f&&!f.nowcast&&!f.receipt&&f.time===latestObsTime()&&age>=0&&age<=1800;
  var id='siata-rain-dots';
  if(!map.getLayer(id))return;
  if(active){
    var time=['get','observedAt'];
    map.setFilter(id,['all',['>=',['coalesce',['get','rain15m'],0],0.1],
      ['>=',time,f.time-900],['<=',time,f.time]]);
  }
  map.setLayoutProperty(id,'visibility',active?'visible':'none');
}
''';
}

/// Carga capas públicas de cámaras urbanas sin mezclarlas con el radar meteorológico.
abstract final class NanoPublicCameraLayersJs {
  /// Consulta la capa oficial de Cali y dibuja ubicaciones, no imágenes inventadas.
  static String build() => r'''
function escPublicCam(v){return String(v==null?'':v).replace(/[&<>"']/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c];});}
function loadCaliFotodeteccion(){
  if(!map||map.getSource('nano-cali-fotodeteccion'))return;
  var u='https://services7.arcgis.com/fHfQ8qeNWagUQB9e/ArcGIS/rest/services/C%C3%A1maras_de_fotodetecci%C3%B3n/FeatureServer/0/query?where=1%3D1&outFields=*&outSR=4326&f=geojson';
  fetch(u,{cache:'no-store'}).then(function(r){if(!r.ok)throw new Error(r.status);return r.json();}).then(function(gj){
    if(!map||!gj||!Array.isArray(gj.features)||!gj.features.length)return;
    map.addSource('nano-cali-fotodeteccion',{type:'geojson',data:gj});
    map.addLayer({id:'nano-cali-fotodeteccion-dots',type:'circle',source:'nano-cali-fotodeteccion',minzoom:9,layout:{visibility:camsVisible?'visible':'none'},
      paint:{'circle-radius':4.5,'circle-color':'#10B981','circle-stroke-width':1,'circle-stroke-color':'#052E16','circle-opacity':0.92}});
    map.on('click','nano-cali-fotodeteccion-dots',function(e){
      var p=e.features[0].properties||{},label=p.ubicacion||p.UBICACION||p.direccion||p.DIRECCION||'Ubicación publicada por Cali';
      new maplibregl.Popup({closeButton:true,offset:8}).setLngLat(e.lngLat)
        .setHTML('<b>Cámara vial · Cali</b><br>'+escPublicCam(label)+'<br><small>Ubicación oficial · no es video en vivo</small><br><a href="https://datos.cali.gov.co/es/dataset/fotodetecciones-anno-2020" target="_blank" rel="noopener">Fuente Datos Abiertos Cali</a>')
        .addTo(map);
    });
    map.on('mouseenter','nano-cali-fotodeteccion-dots',function(){map.getCanvas().style.cursor='pointer';});
    map.on('mouseleave','nano-cali-fotodeteccion-dots',function(){map.getCanvas().style.cursor='';});
  }).catch(function(){});
}
if(map.loaded())loadCaliFotodeteccion();else map.once('load',loadCaliFotodeteccion);
''';
}

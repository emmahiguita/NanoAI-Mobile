// browser_audio_audible.part.dart — Rastreo de pestañas con audio real.
//
// QUÉ HACE: Recuerda qué pestañas reportaron reproducción mediante el puente JS
// y expone una revisión observable para que las píldoras de pestaña actualicen
// su icono de audio aunque el foco multimedia cambie a otra pestaña.
// CÓMO FUNCIONA: Set + marca de tiempo por pestaña con TTL de 5 minutos; la
// pausa/cierre elimina la entrada y sube la revisión.
// POR QUÉ EXISTE: Antes el icono dependía de una única pestaña "activa", por lo
// que desaparecía al abrir varias pestañas aunque la música siguiera sonando.

part of 'browser_audio_handler.dart';

/// Estado de audio por origen, compartido entre el handler y las pestañas.
class BrowserAudioAudibleTracker {
  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final Set<String> _tabs = {};
  final Map<String, DateTime> _seenAt = {};
  static const Duration _ttl = Duration(minutes: 5);

  /// `true` si la pestaña está sonando o lo hizo hace menos de 5 minutos.
  bool isAudible(String tabId) {
    final at = _seenAt[tabId];
    if (at == null) return false;
    if (DateTime.now().difference(at) > _ttl) {
      _tabs.remove(tabId);
      _seenAt.remove(tabId);
      return false;
    }
    return _tabs.contains(tabId);
  }

  /// Actualiza el estado con un evento `audioState` del puente JS.
  void mark(String sourceId, {required bool playing}) {
    final wasAudible = _tabs.contains(sourceId);
    if (playing) {
      _seenAt[sourceId] = DateTime.now();
      _tabs.add(sourceId);
    } else {
      // Pausa explícita, fin de pista o documento sin medio: deja de sonar.
      _tabs.remove(sourceId);
      _seenAt.remove(sourceId);
    }
    if (wasAudible != _tabs.contains(sourceId)) revision.value++;
  }

  /// Elimina el origen al cerrar la pestaña o soltar el controlador.
  void remove(String sourceId) {
    final wasAudible = _tabs.remove(sourceId);
    _seenAt.remove(sourceId);
    if (wasAudible) revision.value++;
  }
}

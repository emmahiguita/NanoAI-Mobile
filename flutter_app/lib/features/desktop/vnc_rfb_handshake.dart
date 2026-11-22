import 'vnc_des.dart';
import 'vnc_rfb_buffer.dart';

/// Etapas del handshake RFB hasta alcanzar el estado operativo (`ready`).
enum VncRfbStage { version, security, challenge, securityResult, serverInit, ready }

/// Datos iniciales del servidor recibidos en `ServerInit`.
class VncServerInitInfo {
  final int width;
  final int height;
  final int depth;
  final String desktopName;
  const VncServerInitInfo({
    required this.width,
    required this.height,
    required this.depth,
    required this.desktopName,
  });
}

/// Gestiona el handshake RFB (3.3 y 3.7/3.8) hasta completar `ServerInit`.
///
/// Qué hace: negocia versión RFB, seguridad (None o VNC Auth DES) y lee
/// dimensiones/nombre del escritorio en `ServerInit`.
/// Cómo funciona: avanza de etapa consumiendo bytes de [VncRfbBuffer] y
/// enviando respuestas por `sendBytes`.
/// Por qué existe: encapsula la máquina de estados previa a `ready`.
class VncRfbHandshake {
  bool legacy33 = false;

  void reset() => legacy33 = false;

  /// Ejecuta las etapas del handshake disponibles en [buf] y devuelve la
  /// etapa resultante (o `VncRfbStage.serverInit` con [onServerInit] listo).
  VncRfbStage step({
    required VncRfbStage stage,
    required VncRfbBuffer buf,
    required String password,
    required void Function(List<int>) sendBytes,
    required void Function(String) onStatus,
    required void Function(String, {bool notifyDisconnected}) onFail,
    required void Function(VncServerInitInfo) onServerInit,
  }) {
    var current = stage;
    if (current == VncRfbStage.version) {
      if (!_handleVersion(buf, sendBytes, onStatus)) return current;
      current = VncRfbStage.security;
    }
    if (current == VncRfbStage.security) {
      final next = _handleSecurity(buf, password, sendBytes, onFail);
      if (next == null) return current;
      current = next;
    }
    if (current == VncRfbStage.challenge) {
      if (!_handleChallenge(buf, password, sendBytes, onStatus)) return current;
      current = VncRfbStage.securityResult;
    }
    if (current == VncRfbStage.securityResult) {
      if (!_handleSecurityResult(buf, sendBytes, (m) => onFail(m, notifyDisconnected: true))) {
        return current;
      }
      current = VncRfbStage.serverInit;
    }
    if (current == VncRfbStage.serverInit) {
      final info = _readServerInit(buf);
      if (info == null) return current;
      onServerInit(info);
      return VncRfbStage.ready;
    }
    return current;
  }

  bool _handleVersion(
    VncRfbBuffer buf,
    void Function(List<int>) sendBytes,
    void Function(String) onStatus,
  ) {
    if (buf.availableBytes < 12) return false;
    final version = String.fromCharCodes(buf.copyBytes(0, 11));
    onStatus('Server: $version');
    legacy33 = version.endsWith('003.003');
    buf.consume(12);
    sendBytes([...version.codeUnits, 0x0a]);
    return true;
  }

  VncRfbStage? _handleSecurity(
    VncRfbBuffer buf,
    String password,
    void Function(List<int>) sendBytes,
    void Function(String, {bool notifyDisconnected}) onFail,
  ) {
    if (legacy33) {
      if (buf.availableBytes < 4) return null;
      final secType = buf.byteDataView(0, 4).getUint32(0);
      buf.consume(4);
      if (secType == 1) {
        sendBytes([1]);
        return VncRfbStage.serverInit;
      }
      if (secType == 2) return VncRfbStage.challenge;
      onFail('Security type 3.3 no soportado: $secType');
      return null;
    }
    if (buf.availableBytes < 1) return null;
    final numTypes = buf.byteAt(0);
    if (buf.availableBytes < 1 + numTypes) return null;
    final types = buf.copyBytes(1, numTypes);
    buf.consume(1 + numTypes);
    if (types.contains(1)) {
      sendBytes([1]);
      return VncRfbStage.securityResult;
    }
    if (types.contains(2)) {
      if (password.isEmpty) {
        onFail('El servidor requiere contraseña VNC (no configurada)', notifyDisconnected: true);
        return null;
      }
      sendBytes([2]);
      return VncRfbStage.challenge;
    }
    onFail('Tipos seguridad no soportados: $types');
    return null;
  }

  bool _handleChallenge(
    VncRfbBuffer buf,
    String password,
    void Function(List<int>) sendBytes,
    void Function(String) onStatus,
  ) {
    if (buf.availableBytes < 16) return false;
    final challenge = buf.copyBytes(0, 16);
    buf.consume(16);
    sendBytes(vncAuthResponse(challenge, vncAuthKey(password)));
    onStatus('VNC Auth: challenge respondido (DES)');
    return true;
  }

  bool _handleSecurityResult(
    VncRfbBuffer buf,
    void Function(List<int>) sendBytes,
    void Function(String) onRejected,
  ) {
    if (buf.availableBytes < 4) return false;
    final result = buf.byteDataView(0, 4).getUint32(0);
    buf.consume(4);
    if (result != 0) {
      var reason = '';
      if (!legacy33 && buf.availableBytes >= 4) {
        final len = buf.byteDataView(0, 4).getUint32(0);
        if (len > 0 && buf.availableBytes >= 4 + len) {
          reason = String.fromCharCodes(buf.copyBytes(4, len));
          buf.consume(4 + len);
        }
      }
      onRejected(reason.isNotEmpty ? 'Autenticación rechazada: $reason' : 'Security result error: $result');
      return false;
    }
    sendBytes([1]);
    return true;
  }

  VncServerInitInfo? _readServerInit(VncRfbBuffer buf) {
    if (buf.availableBytes < 24) return null;
    final bb = buf.byteDataView(0, 24);
    final depth = buf.byteAt(5);
    final nameLen = bb.getUint32(20);
    if (buf.availableBytes < 24 + nameLen) return null;
    final name = String.fromCharCodes(buf.copyBytes(24, nameLen));
    buf.consume(24 + nameLen);
    return VncServerInitInfo(
      width: bb.getUint16(0),
      height: bb.getUint16(2),
      depth: depth,
      desktopName: name,
    );
  }
}

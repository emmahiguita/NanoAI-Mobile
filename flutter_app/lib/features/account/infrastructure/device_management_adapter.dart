import 'package:shared_preferences/shared_preferences.dart';
import '../domain/device_entity.dart';
import '../domain/device_repository.dart';
import 'local_account_storage.dart';

/// Registro local del dispositivo actual; no representa sesiones remotas de Nano PC.
class DeviceManagementAdapter implements DeviceRepository {
  DeviceManagementAdapter({LocalAccountStorage? localStorage})
      : _localStorage = localStorage ?? LocalAccountStorage();
  final LocalAccountStorage _localStorage;

  /// Las fechas corresponden al registro local, nunca a una conexión remota supuesta.
  @override
  Future<List<DeviceEntity>> getDevices(String uid) async {
    final id = await _localStorage.getOrCreateDeviceId();
    final prefs = await SharedPreferences.getInstance();
    final key = 'nano_device_record_$id';
    var created = prefs.getInt(key);
    if (created == null) {
      created = DateTime.now().millisecondsSinceEpoch;
      if (!await prefs.setInt(key, created)) {
        throw StateError('No se pudo guardar el registro del dispositivo.');
      }
    }
    final observed = DateTime.now();
    return [DeviceEntity(
      deviceId: id,
      friendlyName: prefs.getString('nano_device_name_$id') ?? 'Este dispositivo',
      platform: 'android',
      createdAt: DateTime.fromMillisecondsSinceEpoch(created),
      lastSeenAt: observed,
      isCurrentDevice: true,
    )];
  }

  /// Registrar el dispositivo conserva su fecha real y el nombre persistido.
  @override
  Future<DeviceEntity> registerCurrentDevice({
    required String uid, required String friendlyName,
  }) async {
    final devices = await getDevices(uid);
    await renameDevice(uid: uid, deviceId: devices.single.deviceId, newName: friendlyName);
    return (await getDevices(uid)).single;
  }

  /// Solo permite renombrar el dispositivo actual y espera confirmación de escritura.
  @override
  Future<void> renameDevice({required String uid, required String deviceId,
    required String newName}) async {
    final id = await _localStorage.getOrCreateDeviceId();
    final name = newName.trim();
    if (deviceId != id || name.isEmpty || name.length > 80) {
      throw ArgumentError('El nombre debe contener entre 1 y 80 caracteres.');
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString('nano_device_name_$id', name)) {
      throw StateError('No se pudo guardar el nombre.');
    }
  }

  /// Mantiene el contrato sin fingir que borrar una lista local revoca una sesión.
  @override
  Future<void> unlinkDevice({required String uid, required String deviceId}) async {
    throw UnsupportedError('La revocación remota no está disponible en este registro local.');
  }
}
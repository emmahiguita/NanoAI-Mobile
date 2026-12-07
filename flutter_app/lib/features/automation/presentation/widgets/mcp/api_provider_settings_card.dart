import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nanoai/core/providers/api_provider_service_provider.dart';
import 'package:nanoai/core/services/api_credential_selection.dart';
import 'package:nanoai/core/services/api_provider_probe.dart';
import 'package:nanoai/core/services/api_provider_service.dart';
import 'package:nanoai/core/services/remote_inference_config.dart';
import 'package:nanoai/core/theme/nano_motion.dart';
import 'package:nanoai/core/widgets/navigation/nano_nav_constants.dart'
    show kNanoBarScrollReserve, kNanoBarScrollReserveLandscape;
import 'package:nanoai/features/automation/presentation/automation_visual_theme.dart';

import 'api_provider_test_chat.dart';

part 'api_provider_settings_form.dart';
part 'api_provider_desktop_workspace.part.dart';
part 'api_provider_desktop_rail_tile.part.dart';
part 'api_provider_settings_selector.part.dart';
part 'api_provider_settings_form_fields.part.dart';
part 'api_provider_settings_actions.dart';
part 'api_provider_settings_credentials.dart';
part 'api_provider_settings_key_actions.dart';
part 'api_provider_saved_keys_dialog.part.dart';

/// Pantalla de configuración. El borrador vive aquí hasta que se pulsa Guardar.
class McpApiProviderSettingsCard extends ConsumerStatefulWidget {
  const McpApiProviderSettingsCard({
    super.key,
    this.initialProvider,
    this.initialKeyId,
  });

  final ApiProviderKind? initialProvider;
  final String? initialKeyId;

  @override
  ConsumerState<McpApiProviderSettingsCard> createState() =>
      _McpApiProviderSettingsCardState();
}

class _McpApiProviderSettingsCardState
    extends ConsumerState<McpApiProviderSettingsCard>
    with WidgetsBindingObserver {
  final _key = TextEditingController();
  final _keyFocus = FocusNode();
  final _model = TextEditingController();
  final _url = TextEditingController();
  ApiProviderConfig? _config;
  ApiProviderConfig? _active;
  ApiProviderProbe? _probe;
  List<ApiCredentialBadge> _savedKeys = const [];
  String? _selectedKeyId;
  String? _activeKeyId;
  List<String> _models = const [];
  String? _feedback;
  bool _failed = false;
  bool _busy = false;
  bool _showKey = false;
  bool _replaceSelectedKey = false;
  bool _catalogVerified = false;
  bool _responseVerified = false;

  ApiProviderSettingsStore get _store =>
      ref.read(apiProviderSettingsStoreProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  /// Cada pantalla cancela únicamente sus comprobaciones y libera su borrador.
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _probe?.close();
    _key.dispose();
    _keyFocus.dispose();
    _model.dispose();
    _url.dispose();
    super.dispose();
  }

  /// Oculta también el texto del reemplazo cuando la pantalla pierde actividad.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _showKey) {
      setState(() => _showKey = false);
    }
  }

  /// Hidrata el proveedor activo desde el almacén seguro existente.
  Future<void> _load() => _run(() async {
    final active = await _store.load();
    final activeConnection = await describeApiConnection(_store, active);
    final initial = widget.initialProvider;
    final selected = initial == null || initial == active.provider
        ? activeConnection
        : await describeApiConnection(
            _store,
            await _store.loadForProvider(initial),
          );
    if (!mounted) return null;
    _active = active;
    _activeKeyId = activeConnection.credentials.firstOrNull?.id;
    _applyConfig(selected.config, credentials: selected.credentials);
    final requested = widget.initialKeyId;
    if (selected.credentials.any((credential) => credential.id == requested)) {
      _selectedKeyId = requested;
    }
    return null;
  });

  /// Cambia de borrador sin modificar el proveedor activo.
  Future<void> _selectProvider(ApiProviderKind? provider) async {
    if (provider == null || provider == _config?.provider) return;
    await _run(() async {
      final config = await _store.loadForProvider(provider);
      final connection = await describeApiConnection(_store, config);
      if (mounted) _applyConfig(config, credentials: connection.credentials);
      return null;
    });
  }

  /// Carga metadatos y elimina del formulario cualquier clave recién escrita.
  void _applyConfig(
    ApiProviderConfig config, {
    List<ApiCredentialBadge> credentials = const [],
  }) {
    _config = config;
    _savedKeys = credentials;
    _selectedKeyId = credentials.firstOrNull?.id;
    _key.clear();
    _model.text = config.model;
    _url.text = config.baseUrl;
    _models = const [];
    _showKey = false;
    _replaceSelectedKey = false;
    _catalogVerified = false;
    _responseVerified = false;
  }

  /// Serializa las operaciones para evitar cruces de proveedor y de credencial.
  Future<void> _run(Future<String?> Function() action) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _feedback = null;
      _failed = false;
    });
    try {
      final message = await action();
      if (mounted) setState(() => _feedback = message);
    } on ApiProviderException catch (error) {
      _reportError(error.message);
    } on Object {
      _reportError('No se pudo completar la operación. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Publica errores controlados en la pantalla propietaria.
  void _reportError(String message) {
    if (!mounted) return;
    setState(() {
      _feedback = message;
      _failed = true;
    });
  }

  /// Al editar credenciales o destino, los resultados anteriores dejan de valer.
  void _clearResult({bool clearModels = false, bool refresh = false}) {
    if (!refresh &&
        _feedback == null &&
        !_responseVerified &&
        (!clearModels || (_models.isEmpty && !_catalogVerified))) {
      return;
    }
    setState(() {
      _feedback = null;
      _responseVerified = false;
      if (clearModels) {
        _models = const [];
        _catalogVerified = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: AutomationVisual.theme(context),
        child: _buildSettings(),
      );
}

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../../../core/widgets/navigation/nano_drawer_header.dart';
import '../../../profile/presentation/nano_profile_page.dart';
import '../../application/account_providers.dart';
import '../widgets/account_action_groups.dart';
import '../widgets/account_version_label.dart';

/// QUÉ HACE:
/// Pantalla principal `Mi perfil` (`/account`): coordina la barra superior limpia
/// con alternador de vista previa, acción de compartir, el perfil editorial
/// ([NanoProfilePage]) y las acciones de cuenta ([AccountActionGroups]) en el pie.
///
/// CÓMO FUNCIONA:
/// - Envuelve su árbol en un `Material` y `Overlay` local resiliente para garantizar
///   que cualquier menú emergente, selector o tooltip tenga siempre un `OverlayState`
///   válido sin riesgo de error `No Overlay widget found`.
/// - Utiliza `_profileKey` para invocar `shareProfile()` directamente sobre el estado
///   del perfil y alterna `_previewMode` para ocultar controles de edición.
///
/// POR QUÉ:
/// Unifica identidad visual, evita errores de superposición en rutas standalone y
/// mantiene la iconografía en `NanoIcons` / `CupertinoIcons` (< 199 líneas).
class AccountCenterScreen extends ConsumerStatefulWidget {
  const AccountCenterScreen({super.key});

  @override
  ConsumerState<AccountCenterScreen> createState() =>
      _AccountCenterScreenState();
}

class _AccountCenterScreenState extends ConsumerState<AccountCenterScreen> {
  final _profileKey = GlobalKey<NanoProfilePageState>();
  bool _previewMode = false;

  /// Regresa del modo vista previa a edición, o hace pop seguro hacia `/settings`.
  void _handleBack(BuildContext context) {
    if (_previewMode) {
      setState(() => _previewMode = false);
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/settings');
    }
  }

  /// Construye la estructura de `Mi perfil` protegida con un `Overlay` local.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final session = ref.watch(sessionGateProvider);

    return Material(
      color: colors.backgroundPrimary,
      child: Overlay.wrap(
        child: Scaffold(
          backgroundColor: colors.backgroundPrimary,
          appBar: AppBar(
            title: NanoDrawerHeader(
              child: Text(
                _previewMode ? 'Vista previa' : 'Mi perfil',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            titleTextStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: colors.onSurface,
            ),
            centerTitle: false,
            backgroundColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              tooltip: _previewMode ? 'Volver a editar' : 'Atrás',
              icon: Icon(CupertinoIcons.back, color: colors.onSurface, size: 21),
              onPressed: () => _handleBack(context),
            ),
            actions: [
              IconButton(
                tooltip: _previewMode ? 'Editar' : 'Vista previa',
                icon: Icon(
                  _previewMode ? CupertinoIcons.pencil : CupertinoIcons.eye,
                  color: colors.onSurface,
                  size: 20,
                ),
                onPressed: () => setState(() => _previewMode = !_previewMode),
              ),
              IconButton(
                tooltip: 'Compartir',
                icon: Icon(NanoIcons.share, color: colors.onSurface, size: 20),
                onPressed: () => _profileKey.currentState?.shareProfile(),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: NanoProfilePage(
            key: _profileKey,
            previewMode: _previewMode,
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AccountActionGroups(planTier: session.profile.planTier),
                const AccountVersionLabel(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

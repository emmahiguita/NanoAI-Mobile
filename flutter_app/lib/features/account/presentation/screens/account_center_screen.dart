import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/navigation/nano_shell_bar_scope.dart';
import '../../application/account_providers.dart';
import '../controllers/profile_editor_draft.dart';
import '../widgets/profile_edit_sheet.dart';
import '../widgets/profile_identity_header.dart';
import '../widgets/account_action_groups.dart';
import '../widgets/profile_account_actions.dart';
import '../widgets/account_version_label.dart';

/// Centro de cuenta: identidad persistida, navegación agrupada y salida de sesión.
class AccountCenterScreen extends ConsumerStatefulWidget {
  const AccountCenterScreen({super.key});
  @override
  ConsumerState<AccountCenterScreen> createState() =>
      _AccountCenterScreenState();
}

class _AccountCenterScreenState extends ConsumerState<AccountCenterScreen> {
  bool _editing = false;

  /// Cada edición recibe un borrador nuevo, liberado por la página de edición.
  /// Cancelar no altera la identidad visible ni permite abrir dos editores.
  Future<void> _edit() async {
    if (_editing) return;
    setState(() => _editing = true);
    final session = ref.read(sessionGateProvider);
    try {
      final saved = await ProfileEditSheet.show(
        context,
        ProfileEditorDraft(session.profile, session.user),
      );
      if (mounted && saved == true) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Perfil actualizado.')));
      }
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  /// Lee un único estado de sesión y conserva el scroll al volver de un destino.
  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final session = ref.watch(sessionGateProvider);
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: const Text('Mi perfil'),
        titleTextStyle: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
        centerTitle: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/settings'),
        ),
      ),
      body: NanoShellBarScope(
        slotId: 'account-center',
        child: SafeArea(
          top: false,
          bottom: false,
          child: Builder(
            builder: (context) => SingleChildScrollView(
              key: const PageStorageKey('nano-account-center'),
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ProfileIdentityHeader(session: session),
                      AccountActionGroups(
                        planTier: session.profile.planTier,
                        onEditProfile: _editing ? null : _edit,
                      ),
                      const SizedBox(height: 24),
                      const ProfileAccountActions(),
                      const AccountVersionLabel(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

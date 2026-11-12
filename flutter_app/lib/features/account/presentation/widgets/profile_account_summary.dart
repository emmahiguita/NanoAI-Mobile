import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/glass_surface.dart';
import '../../domain/auth_state.dart';

/// Resumen de solo lectura de la cuenta del usuario autenticado.
///
/// - QUÉ HACE: Muestra datos reales de [AuthState]: correo de acceso y su
///   verificación, modo de sesión, sincronización, fechas de alta y último
///   acceso, y el porcentaje de perfil completado.
/// - CÓMO SE CONECTA: [AccountCenterScreen] lo coloca bajo la cabecera; no
///   escribe estado, la edición sigue en los acordeones del formulario.
/// - POR QUÉ: Sustituye las antiguas métricas fijas («AES-256», «Activo»), que
///   no reflejaban el estado del usuario. Si un dato falta se muestra «—».
class ProfileAccountSummary extends StatelessWidget {
  final AuthState session;
  const ProfileAccountSummary({super.key, required this.session});

  /// Fecha corta dd/mm/aaaa sin añadir dependencias de localización.
  static String _date(DateTime? d) {
    if (d == null) return '—';
    final l = d.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final profile = session.profile;
    final user = session.user;
    final email = user.email.isNotEmpty ? user.email : profile.email;
    final ratio = profile.completionRatio;
    final offline = session.status == AuthStatus.offlineAuthenticated;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: GlassSurface(
        radius: 16,
        interactive: false,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CompletionBar(ratio: ratio, colors: colors),
            const SizedBox(height: 10),
            _SummaryRow(
              icon: Icons.mail_outline_rounded,
              label: 'Correo de acceso',
              value: email.isEmpty ? '—' : email,
              badge: user.isLocalAccount
                  ? 'Local'
                  : (user.isEmailVerified ? 'Verificado' : 'Sin verificar'),
              badgeColor: user.isLocalAccount
                  ? colors.onSurfaceVariant
                  : (user.isEmailVerified ? colors.success : colors.error),
              colors: colors,
            ),
            _SummaryRow(
              icon: Icons.cloud_outlined,
              label: 'Sesión',
              value: offline ? 'Validada sin conexión' : 'Validada en línea',
              colors: colors,
            ),
            _SummaryRow(
              icon: Icons.sync_rounded,
              label: 'Sincronización',
              value: profile.syncEnabled
                  ? 'Activada'
                  : 'Solo en este dispositivo',
              colors: colors,
            ),
            _SummaryRow(
              icon: Icons.event_available_outlined,
              label: 'Miembro desde',
              value: _date(profile.createdAt),
              colors: colors,
            ),
            _SummaryRow(
              icon: Icons.history_rounded,
              label: 'Último acceso',
              value: _date(profile.lastLoginAt),
              colors: colors,
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra de progreso con el porcentaje de campos personales completados.
class _CompletionBar extends StatelessWidget {
  final double ratio;
  final NanoColors colors;
  const _CompletionBar({required this.ratio, required this.colors});

  @override
  Widget build(BuildContext context) {
    final percent = (ratio * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Perfil completado',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                ),
              ),
            ),
            Text(
              '$percent %',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 5,
            backgroundColor: colors.outlineVariant.withValues(alpha: 0.30),
            valueColor: AlwaysStoppedAnimation(colors.primary),
          ),
        ),
      ],
    );
  }
}

/// Fila etiqueta–valor; el valor se recorta para respetar el ancho disponible.
class _SummaryRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final String? badge;
  final Color? badgeColor;
  final NanoColors colors;

  const _SummaryRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.colors,
    this.badge,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.onSurfaceVariant),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
              ),
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: 6),
            Text(
              badge!,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: badgeColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

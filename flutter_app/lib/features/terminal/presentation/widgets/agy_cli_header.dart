import 'package:flutter/material.dart';
import '../../agy_bridge_server.dart';
import '../../agy_session_helper.dart';

/// Identidad visual real del CLI. Se dibuja fuera del grid ANSI para evitar
/// degradarla a bloques de texto y muestra la cuenta de Google y el motor activo.
class AgyCliHeader extends StatelessWidget {
  const AgyCliHeader({super.key});

  static const assetPath = 'assets/nano/antigravity_logo.png';

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AgyBridgeServer.instance.stateRevision,
      builder: (context, _, _) => _buildHeader(context),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final email = AgySessionHelper.readActiveAccountEmail('');
    final model = AgyBridgeServer.instance.activeModel;
    final plan = AgyBridgeServer.instance.subscriptionPlan;
    final hasEmail = email != null && email.isNotEmpty;
    final emailLine = hasEmail
        ? (plan != null && plan.isNotEmpty
              ? 'Google: $email · $plan'
              : 'Google: $email')
        : 'Sin cuenta Google vinculada (usa /login)';
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        final logoSize = compact ? 58.0 : 68.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.42),
              ),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 10 : 14,
              8,
              compact ? 10 : 14,
              10,
            ),
            child: Row(
              children: [
                Semantics(
                  image: true,
                  label: 'Logo de Antigravity',
                  child: Image.asset(
                    assetPath,
                    width: logoSize,
                    height: logoSize,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    cacheWidth:
                        (logoSize * MediaQuery.devicePixelRatioOf(context))
                            .round()
                            .clamp(64, 256),
                    gaplessPlayback: true,
                  ),
                ),
                SizedBox(width: compact ? 10 : 14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Nano Antigravity CLI',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.15,
                                ),
                          ),
                          Text(
                            '1.6.0-nano',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'PTY real · $model',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        emailLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: hasEmail
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

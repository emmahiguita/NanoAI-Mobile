part of 'browser_credentials_sheet.dart';

class _CredentialsListView extends StatelessWidget {
  final List<dynamic> filtered;
  final ThemeData theme;
  final String? currentDomain;
  final Set<String> revealedIds;
  final ValueChanged<String> onToggleReveal;
  final void Function(dynamic cred, String user, String pass) onAutofill;
  final ValueChanged<String> onDelete;

  const _CredentialsListView({
    required this.filtered,
    required this.theme,
    required this.currentDomain,
    required this.revealedIds,
    required this.onToggleReveal,
    required this.onAutofill,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    if (filtered.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'No hay contraseñas guardadas en la bóveda cifrada',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
      );
    }

    /// Usa renderizado perezoso dentro del área acotada por NanoViewportColumn,
    /// evitando el cuello de botella de shrinkWrap cuando hay muchas credenciales.
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final cred = filtered[index];
        final isCurrent =
            currentDomain != null &&
            (cred.domain.contains(currentDomain!) ||
                currentDomain!.contains(cred.domain));
        return BrowserCredentialTile(
          credential: cred,
          isRevealed: revealedIds.contains(cred.id),
          isCurrentSite: isCurrent,
          onToggleReveal: () => onToggleReveal(cred.id),
          onAutofill: (user, pass) => onAutofill(cred, user, pass),
          onDelete: () => onDelete(cred.id),
        );
      },
    );
  }
}

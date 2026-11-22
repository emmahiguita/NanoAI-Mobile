import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// QUÉ HACE:
/// Renderiza la superficie visual de portada del perfil con degradado o imagen,
/// capa de contraste (`scrim`), botón `Portada` y tarjeta profesional superpuesta.
///
/// CÓMO FUNCIONA:
/// - Acota `textScaler` dentro del banner compacto (`maxScaleFactor: 1.2`) para
///   proteger la geometría fija del encabezado.
/// - Respeta [avatarClearance] en el margen izquierdo de la tarjeta profesional
///   cuando la portada aloja el avatar superpuesto, evitando colisiones visuales.
///
/// POR QUÉ:
/// Garantiza cero desbordes (`RenderFlex overflow`) tanto en modo vertical como en
/// horizontal y en la vista previa del editor (< 199 líneas).
class NanoCoverBannerSurface extends StatelessWidget {
  const NanoCoverBannerSurface({
    super.key,
    required this.coverProvider,
    required this.presetColors,
    required this.scrim,
    required this.borderColor,
    required this.hasCard,
    required this.cardTitle,
    required this.cardSubtitle,
    required this.cardStyle,
    required this.accent,
    this.height = 164,
    this.avatarClearance = 108,
    this.previewMode = false,
    this.onEditCard,
    this.onCoverMenu,
  });

  final ImageProvider? coverProvider;
  final List<Color> presetColors;
  final double scrim, height, avatarClearance;
  final Color borderColor, accent;
  final bool hasCard, previewMode;
  final String cardTitle, cardSubtitle, cardStyle;
  final VoidCallback? onEditCard, onCoverMenu;

  /// Construye el banner con imagen/degradado, filtro de contraste y controles.
  @override
  Widget build(BuildContext context) {
    final isStudioPreview = previewMode && onCoverMenu == null;
    final leftInset = isStudioPreview ? 0.0 : avatarClearance;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: presetColors,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (coverProvider != null)
              Image(
                image: coverProvider!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            if (scrim > 0.01)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: scrim * 0.42),
                      Colors.black.withValues(alpha: scrim),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!previewMode && onCoverMenu != null)
                    Align(
                      alignment: Alignment.topRight,
                      child: _buildCoverButton(),
                    ),
                  if (hasCard) ...[
                    const SizedBox(height: 6),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(left: leftInset),
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: _buildPresentationCard(),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Construye el botón flotante `Portada` en la esquina superior derecha del banner.
  Widget _buildCoverButton() => Material(
    color: Colors.black.withValues(alpha: 0.48),
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onCoverMenu,
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.camera, size: 14, color: Colors.white),
            SizedBox(width: 6),
            Text(
              'Portada',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// Construye la tarjeta profesional neutra (`glass`, `minimal` o `pill`).
  Widget _buildPresentationCard() {
    final isMinimal = cardStyle == 'minimal';
    final isPill = cardStyle == 'pill';
    final radius = BorderRadius.circular(isPill ? 999 : 12);
    return Material(
      color: isMinimal
          ? Colors.transparent
          : Colors.black.withValues(alpha: isPill ? 0.56 : 0.44),
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: previewMode ? null : onEditCard,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: isPill ? 14 : 11, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: isMinimal ? null : Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (cardTitle.trim().isNotEmpty)
                Text(
                  cardTitle.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Inter', fontSize: 13.5,
                    fontWeight: FontWeight.w700, color: Colors.white,
                  ),
                ),
              if (cardSubtitle.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  cardSubtitle.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter', fontSize: 11.5, height: 1.2,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'login_auth_header.dart';

/// Disposición responsiva móvil de la pantalla de inicio de sesión.
///
/// Qué hace: Organiza la zona superior de Nano Owl (`LoginAuthHeader`), la zona
/// central del formulario (`form`) y el pie (`footer`) con scroll seguro.
/// Cómo se conecta: Es el contenedor de estructura dentro de `LoginScreen`.
/// Por qué toma estas decisiones: Adapta márgenes e inclinación entre modo
/// vertical y horizontal móvil sin añadir barras laterales de escritorio,
/// evitando cortes con el teclado virtual o escalas de fuente grandes.
class LoginPageLayout extends StatelessWidget {
  const LoginPageLayout({super.key, required this.form, required this.footer});

  final Widget form, footer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      final isLandscape = size.maxWidth >= 700 && size.maxWidth > size.maxHeight;
      final compact = size.maxHeight < 660;
      final horizontalPad = size.maxWidth < 360 ? 16.0 : 22.0;
      final verticalPad = compact ? 8.0 : (size.maxHeight < 620 ? 14.0 : 20.0);
      final access = Column(
        mainAxisSize: MainAxisSize.min,
        children: [form, SizedBox(height: compact ? 10 : 14), footer],
      );

      return SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPad,
          vertical: verticalPad,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (size.maxHeight - verticalPad * 2).clamp(
              0.0,
              double.infinity,
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isLandscape ? 760 : 340),
              child: isLandscape
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Expanded(
                          flex: 5,
                          child: LoginAuthHeader(isLandscape: true),
                        ),
                        const SizedBox(width: 32),
                        Expanded(flex: 6, child: access),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const LoginAuthHeader(isLandscape: false),
                        SizedBox(height: compact ? 10 : 14),
                        access,
                      ],
                    ),
            ),
          ),
        ),
      );
    },
  );
}

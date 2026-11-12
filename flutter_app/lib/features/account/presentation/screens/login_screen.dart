import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/account_providers.dart';
import '../../domain/account_exceptions.dart';
import '../../domain/auth_state.dart';
import '../widgets/frost_login_surface.dart';
import '../widgets/login_access_form.dart';
import '../widgets/login_page_layout.dart';

/// Pantalla principal de inicio de sesión de Nano AI.
///
/// Qué hace: Coordina el estado del formulario, la autenticación con credenciales,
/// Google y modo autónomo local, y redirige a `/dashboard` al autenticar.
/// Cómo se conecta: Consume `authControllerProvider` y `sessionGateProvider` y
/// delega la interfaz a `FrostLoginSurface`, `LoginPageLayout` y `LoginAccessForm`.
/// Por qué toma estas decisiones: Mantiene intacta la lógica de sesión real mientras
/// presenta la identidad visual Liquid Glass con Nano Owl y pie `Dev emm Ai`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController(), _password = TextEditingController();
  String? _errorMessage;
  bool _isLoading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Una operación en vuelo; siempre libera la carga, incluso si hay excepción.
  Future<void> _submit(Future<String?> Function() action) async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    String? error;
    var cancelled = false;
    try {
      error = await action();
    } on GoogleSignInCancelledException {
      cancelled = true;
    } catch (_) {
      error = 'No se pudo iniciar sesión. Intenta de nuevo.';
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = error;
        });
      }
    }
    if (mounted && error == null && !cancelled) context.go('/session-gate');
  }

  void _handleLogin() {
    if (!_formKey.currentState!.validate()) return;
    _submit(
      () => ref
          .read(authControllerProvider.notifier)
          .login(email: _email.text, password: _password.text),
    );
  }

  // Reutiliza la sesión de Google detectada en el navegador o abre el selector si no existe.
  void _handleGoogle() => _submit(
    () => ref.read(authControllerProvider.notifier).continueWithGoogle(),
  );

  // Conserva el acceso local existente y sus proveedores de almacenamiento.
  void _handleAutonomousLocal() {
    final auth = ref.read(authControllerProvider.notifier);
    _submit(() async {
      final loginError = await auth.login(
        email: 'operador@nano.local',
        password: 'nano-local-key',
      );
      if (loginError != null) {
        return auth.register(
          email: 'operador@nano.local',
          password: 'nano-local-key',
          displayName: 'Operador Soberano',
        );
      }
      return null;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(sessionGateProvider, (previous, next) {
      // Una cuenta observada no debe cerrar un formulario abierto encima.
      if (mounted && !_isLoading && ModalRoute.isCurrentOf(context) == true &&
          next.isAuthenticated) {
        context.go('/session-gate');
      }
    });
    return FrostLoginSurface(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LoginPageLayout(
            form: Form(
              key: _formKey,
              child: LoginAccessForm(
                email: _email,
                password: _password,
                busy: _isLoading,
                error: _errorMessage,
                onLogin: _handleLogin,
                onGoogle: _handleGoogle,
                onLocal: _handleAutonomousLocal,
                onForgot: () => context.push('/auth/forgot-password'),
              ),
            ),
            footer: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    const Text(
                      '¿No tienes cuenta?',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        color: FrostLoginSurface.slateBlueGrey,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    GestureDetector(
                      onTap: _isLoading
                          ? null
                          : () => context.push('/auth/register'),
                      child: const Text(
                        'Crear cuenta',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: FrostLoginSurface.nanoBlue,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Dev emm Ai',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.0,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: FrostLoginSurface.slateBlueGrey.withValues(
                      alpha: 0.65,
                    ),
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

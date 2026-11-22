import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/theme/nano_type.dart';
import '../../../../core/widgets/nano_components.dart';
import '../../../../core/widgets/nano_owl_avatar.dart';
import '../../application/account_providers.dart';
import '../widgets/google_sign_in_sheet.dart';
import '../widgets/register_country_picker.dart';
import '../widgets/register_form_fields.dart';

part 'register_actions.part.dart';

/// Presenta el formulario de registro y el acceso con Google.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  CountryInfo _selectedCountry = kNanoCountries.first;
  bool _acceptTerms = true;
  String? _errorMessage;
  bool _isLoading = false;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: colors.onSurface),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/auth/login'),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isLandscape =
                constraints.maxWidth > constraints.maxHeight &&
                constraints.maxWidth >= 600;
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(
                horizontal: NanoSpacing.lg,
                vertical: NanoSpacing.sm,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - NanoSpacing.sm * 2).clamp(
                    0.0,
                    double.infinity,
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isLandscape ? 540 : 420,
                    ),
                    child: Form(
                      key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: NanoOwlAvatar(size: 52, state: NanoOwlState.idle),
                  ),
                  const SizedBox(height: NanoSpacing.sm),
                  Text(
                    'Crear Cuenta Profesional',
                    textAlign: TextAlign.center,
                    style: NanoType.headline(colors.onSurface),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Configura tu identidad y conecta tu entorno Nano',
                    textAlign: TextAlign.center,
                    style: NanoType.caption(colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: NanoSpacing.lg),
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(NanoSpacing.sm),
                      decoration: BoxDecoration(
                        color: colors.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(NanoRadius.small),
                        border: Border.all(
                          color: colors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: NanoType.caption(colors.error),
                      ),
                    ),
                    const SizedBox(height: NanoSpacing.md),
                  ],
                  RegisterFormInputs(
                    firstNameController: _firstNameController,
                    lastNameController: _lastNameController,
                    phoneController: _phoneController,
                    emailController: _emailController,
                    passwordController: _passwordController,
                    confirmController: _confirmController,
                    selectedCountry: _selectedCountry,
                    onSelectCountry: () {
                      showNanoCountryPicker(
                        context: context,
                        colors: colors,
                        onSelected: (country) =>
                            setState(() => _selectedCountry = country),
                      );
                    },
                    acceptTerms: _acceptTerms,
                    onAcceptTermsChanged: (v) =>
                        setState(() => _acceptTerms = v ?? false),
                    colors: colors,
                  ),
                  const SizedBox(height: NanoSpacing.lg),
                  NanoActionButton(
                    label: _isLoading
                        ? 'Creando cuenta profesional...'
                        : 'Crear cuenta profesional',
                    primary: true,
                    expanded: true,
                    onPressed: _isLoading ? null : _handleRegister,
                  ),
                  const SizedBox(height: NanoSpacing.sm),
                  NanoActionButton(
                    label: 'Continuar con Google',
                    primary: false,
                    expanded: true,
                    icon: Icons.g_mobiledata_rounded,
                    onPressed: _isLoading ? null : _handleGoogle,
                  ),
                  const SizedBox(height: NanoSpacing.md),
                ],
              ),
            ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

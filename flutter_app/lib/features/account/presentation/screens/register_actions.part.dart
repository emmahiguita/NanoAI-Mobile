part of 'register_screen.dart';

/// Resuelve el registro antes de que el guardián de sesión seleccione la ruta.
extension _RegisterActions on _RegisterScreenState {
  /// Delega el destino a la sesión resuelta tras crear la cuenta.
  Future<void> _handleRegister() async {
    if (_isLoading) return;
    if (!_acceptTerms) {
      setState(() {
        _errorMessage =
            'Debes aceptar los Términos y Condiciones para continuar.';
      });
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final fullPhone =
        '${_selectedCountry.dialCode} ${_phoneController.text.trim()}';
    final displayName = '$firstName $lastName'.trim();

    final error = await ref
        .read(authControllerProvider.notifier)
        .register(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          displayName: displayName,
          firstName: firstName,
          lastName: lastName,
          phone: fullPhone,
          country: _selectedCountry.name,
        );

    if (mounted) {
      setState(() {
        _isLoading = false;
        _errorMessage = error;
      });
      if (error == null) {
        context.go('/session-gate');
      }
    }
  }

  void _handleGoogle() async {
    final success = await GoogleSignInSheet.show(context);
    if (success == true && mounted) {
      context.go('/session-gate');
    }
  }
}

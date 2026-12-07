import 'package:go_router/go_router.dart';

import '../../features/account/presentation/screens/session_gate_screen.dart';
import '../../features/account/presentation/screens/login_screen.dart';
import '../../features/account/presentation/screens/register_screen.dart';
import '../../features/account/presentation/screens/forgot_password_screen.dart';
import '../../features/account/presentation/screens/email_verification_screen.dart';
import '../../features/account/presentation/screens/account_center_screen.dart';
import '../../features/account/presentation/screens/subscription_plans_screen.dart';
import '../../features/account/presentation/screens/devices_screen.dart';
import '../../features/account/presentation/screens/support_nano_screen.dart';
import 'app_router_pages.dart';

/// Mantiene juntas las entradas de cuenta con la misma política de página.
List<GoRoute> nanoAccountRoutes() => [
  GoRoute(
    path: '/session-gate',
    pageBuilder: (_, state) => NoTransitionPage<void>(
      key: state.pageKey,
      child: SessionGateScreen(
        nextRoute: state.uri.queryParameters['next'],
      ),
    ),
  ),
  GoRoute(
    path: '/auth/login',
    pageBuilder: (_, state) => nanoRoutePage(state, const LoginScreen()),
  ),
  GoRoute(
    path: '/auth/register',
    pageBuilder: (_, state) => nanoRoutePage(state, const RegisterScreen()),
  ),
  GoRoute(
    path: '/auth/forgot-password',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const ForgotPasswordScreen()),
  ),
  GoRoute(
    path: '/auth/verify-email',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const EmailVerificationScreen()),
  ),
  GoRoute(
    path: '/account',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const AccountCenterScreen()),
  ),
  GoRoute(
    path: '/account/subscription',
    pageBuilder: (_, state) =>
        nanoRoutePage(state, const SubscriptionPlansScreen()),
  ),
  GoRoute(
    path: '/account/devices',
    pageBuilder: (_, state) => nanoRoutePage(state, const DevicesScreen()),
  ),
  GoRoute(
    path: '/account/support',
    pageBuilder: (_, state) => nanoRoutePage(state, const SupportNanoScreen()),
  ),
];

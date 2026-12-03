import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/auth/authentication_bloc/authentication_bloc.dart';
import 'package:pos_billing/bloc/auth/login_bloc/login_bloc.dart';
import 'package:pos_billing/components/toast/app_toast.dart';
import 'package:pos_billing/ui/auth/login_screen.dart';
import 'package:pos_billing/ui/auth/splash_screen.dart';
import 'package:pos_billing/ui/dashboard/dashboard_screen.dart';

/// Home of the app – shows Splash, Login or the Dashboard from [AuthenticationBloc].
/// When the user is signed out (Log out, or any API answers 401) every open screen is closed
/// and the login screen comes back.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthenticationBloc, AuthenticationState>(
      listenWhen: (prev, next) =>
          next is UnauthenticatedState && prev is! UnauthenticatedState,
      listener: (context, state) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        final message = (state as UnauthenticatedState).message;
        if (message != null)
          AppToast.info(context, message, title: 'Signed out');
      },
      builder: (context, state) {
        final Widget child = switch (state) {
          AuthCheckingState() => const SplashScreen(key: ValueKey('splash')),
          AuthFailedState(:final title, :final message) => SplashScreen(
            key: const ValueKey('splash-error'),
            errorTitle: title,
            errorMessage: message,
            onRetry: () =>
                context.read<AuthenticationBloc>().add(const AppStartedEvent()),
            onBackToLogin: () =>
                context.read<AuthenticationBloc>().add(const LogoutEvent()),
          ),
          UnauthenticatedState() => BlocProvider(
            key: const ValueKey('login'),
            create: (context) => LoginBloc(),
            child: const LoginScreen(),
          ),
          AuthenticatedState(:final session) => DashboardScreen(
            key: ValueKey('dashboard-${session.token}'),
          ),
        };
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOutCubic,
          child: child,
        );
      },
    );
  }
}

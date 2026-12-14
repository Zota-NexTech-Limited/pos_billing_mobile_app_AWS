import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/auth/authentication_bloc/authentication_bloc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/ui/auth/auth_gate.dart';
import 'package:pos_billing/helper/fresh_data_observer.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    // Sign-in state for the whole app (login, logout, session expiry).
    BlocProvider(
      create: (context) => AuthenticationBloc()..add(const AppStartedEvent()),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Pos Billing',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          surface: AppColors.background,
          error: AppColors.error,
        ),
        fontFamily: 'PlusJakartaSans',
      ),
      // fresh API data on every screen open – see FreshDataObserver
      navigatorObservers: [FreshDataObserver()],
      home: const AuthGate(),
    );
  }
}

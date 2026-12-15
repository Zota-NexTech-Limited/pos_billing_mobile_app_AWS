import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pos_billing/bloc/auth/authentication_bloc/authentication_bloc.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/helper/device_integrity.dart';
import 'package:pos_billing/ui/auth/auth_gate.dart';
import 'package:pos_billing/helper/fresh_data_observer.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (DeviceIntegrity.shouldBlock) {
    runApp(const BlockedDeviceApp());
    return;
  }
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

/// Shown instead of the app on a rooted / jailbroken phone (see DeviceIntegrity).
class BlockedDeviceApp extends StatelessWidget {
  const BlockedDeviceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Pos Billing',
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.gpp_bad_rounded, size: 64, color: Colors.redAccent),
                  SizedBox(height: 16),
                  Text(
                    'Device not supported',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'This device appears to be rooted or jailbroken. For the security of '
                    'payments and customer data, Pos Billing can\'t run on it.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

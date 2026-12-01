import 'package:flutter/material.dart';
import 'package:pos_billing/helper/colors.dart';
import 'package:pos_billing/ui/dashboard/dashboard_screen.dart';

void main() {
  runApp(const MyApp());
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
        scaffoldBackgroundColor: COLORS.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: COLORS.primary,
          primary: COLORS.primary,
          secondary: COLORS.secondary,
          surface: COLORS.background,
          error: COLORS.error,
        ),
        fontFamily: 'PlusJakartaSans',
      ),
      home: const DashboardScreen(),
    );
  }
}

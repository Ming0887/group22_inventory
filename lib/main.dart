import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'screens/main_navigation.dart';
import 'utils/app_theme.dart';
import 'services/notification_service.dart';
import 'viewmodels/auth_view_model.dart';
import 'config/app_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.usesSupabase) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabasePublishableKey,
    );
  }
  await NotificationService.instance.initialize();
  runApp(const SmartStockApp());
}

class SmartStockApp extends StatefulWidget {
  const SmartStockApp({super.key});
  @override
  State<SmartStockApp> createState() => _SmartStockAppState();
}

class _SmartStockAppState extends State<SmartStockApp> {
  bool darkMode = false;
  final AuthViewModel _auth = AuthViewModel();

  @override
  void initState() {
    super.initState();
    _auth.initialize();
  }

  @override
  void dispose() {
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _auth,
    builder: (_, __) => MaterialApp(
      title: 'Smart Inventory & Expiration Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
      home: _auth.isInitializing
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _auth.session == null
          ? LoginScreen(
              auth: _auth,
              onThemeChanged: (value) => setState(() => darkMode = value),
            )
          : MainNavigation(
              email: _auth.session!.email,
              initialName: _auth.session!.name,
              token: _auth.session!.token,
              onLogout: _auth.logout,
              onThemeChanged: (value) => setState(() => darkMode = value),
            ),
    ),
  );
}

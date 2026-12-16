import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'screens/main_navigation.dart';
import 'utils/app_theme.dart';
import 'services/auth_service.dart';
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
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: true,
        persistSession: true,
      ),
    );
  }
  await NotificationService.instance.initialize();
  if (AppConfig.usesSupabase) {
    _watchSupabaseSession();
  }
  runApp(const SmartStockApp());
}

/// Keeps the app from sitting on an authenticated screen with a dead token.
/// The actual sign-out is delegated to [AuthService] so the Supabase client and
/// any persisted credentials are cleared through a single code path.
void _watchSupabaseSession() {
  var signingOut = false;
  Supabase.instance.client.auth.onAuthStateChange.listen((state) async {
    // gotrue 2.x exposes no TOKEN_REFRESH_FAILED event; a TOKEN_REFRESHED with a
    // null session is the same signal (refresh failed and nothing is left).
    final expired =
        state.event == AuthChangeEvent.signedOut ||
        (state.event == AuthChangeEvent.tokenRefreshed && state.session == null);
    if (!expired || signingOut) return;
    signingOut = true;
    try {
      debugPrint('SmartStock: Supabase session ended, clearing credentials.');
      await AuthService().logout();
    } catch (e) {
      debugPrint('SmartStock: sign-out after session loss failed: $e');
    } finally {
      signingOut = false;
    }
  });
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

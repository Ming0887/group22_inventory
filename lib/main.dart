import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'utils/app_theme.dart';

void main() => runApp(const SmartStockApp());

class SmartStockApp extends StatefulWidget {
  const SmartStockApp({super.key});
  @override
  State<SmartStockApp> createState() => _SmartStockAppState();
}

class _SmartStockAppState extends State<SmartStockApp> {
  bool darkMode = false;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SmartStock', debugShowCheckedModeBanner: false,
    theme: AppTheme.light, darkTheme: AppTheme.dark,
    themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
    home: LoginScreen(onThemeChanged: (value) => setState(() => darkMode = value)),
  );
}

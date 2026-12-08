import 'package:flutter/foundation.dart';
import '../models/auth_session.dart';
import '../services/auth_service.dart';

class AuthViewModel extends ChangeNotifier {
  final AuthService _service;
  AuthSession? session;
  bool isInitializing = true;
  bool isSubmitting = false;
  String? error;

  AuthViewModel({AuthService? service}) : _service = service ?? AuthService();

  Future<void> initialize() async {
    try {
      session = await _service.restoreSession();
    } finally {
      isInitializing = false;
      notifyListeners();
    }
  }

  Future<bool> login(String email, String password) =>
      _submit(() => _service.login(email: email, password: password));

  Future<bool> register(String name, String email, String password) => _submit(
    () => _service.register(name: name, email: email, password: password),
  );

  Future<bool> _submit(Future<AuthSession> Function() request) async {
    isSubmitting = true;
    error = null;
    notifyListeners();
    try {
      session = await request();
      return true;
    } catch (e) {
      error = e.toString();
      return false;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _service.logout();
    session = null;
    notifyListeners();
  }
}

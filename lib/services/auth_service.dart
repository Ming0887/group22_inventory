import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/app_config.dart';
import '../models/auth_session.dart';

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);
  @override
  String toString() => message;
}

/// Auth REST client plus encrypted, platform-backed token persistence.
/// A real backend is selected with API_BASE_URL; the fallback is deliberately
/// an offline coursework demo so the application remains runnable on a phone.
class AuthService {
  static const _authRequestTimeout = Duration(seconds: 20);
  static const _tokenKey = 'smartstock.access_token';
  static const _emailKey = 'smartstock.user_email';
  static const _nameKey = 'smartstock.user_name';
  final FlutterSecureStorage _storage;
  final http.Client _client;

  AuthService({FlutterSecureStorage? storage, http.Client? client})
    : _storage = storage ?? const FlutterSecureStorage(),
      _client = client ?? http.Client();

  Future<AuthSession?> restoreSession() async {
    if (AppConfig.usesSupabase) {
      final session = Supabase.instance.client.auth.currentSession;
      final user = Supabase.instance.client.auth.currentUser;
      if (session == null || user == null || user.email == null) return null;
      return AuthSession(
        token: session.accessToken,
        email: user.email!,
        name: _supabaseName(user),
      );
    }
    final values = await _storage.readAll();
    final token = values[_tokenKey];
    final email = values[_emailKey];
    final name = values[_nameKey];
    if (token == null || email == null || name == null) return null;
    return AuthSession(token: token, email: email, name: name);
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    if (AppConfig.usesSupabase) return _loginSupabase(email, password);
    if (AppConfig.usesRemoteApi) {
      return _request('/auth/login', {'email': email, 'password': password});
    }
    return _saveDemoSession(email: email, name: _nameFromEmail(email));
  }

  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    if (AppConfig.usesSupabase) return _registerSupabase(name, email, password);
    if (AppConfig.usesRemoteApi) {
      return _request('/auth/register', {
        'name': name,
        'email': email,
        'password': password,
      });
    }
    return _saveDemoSession(email: email, name: name.trim());
  }

  Future<AuthSession> _request(String path, Map<String, String> body) async {
    try {
      final response = await _client
          .post(
            Uri.parse('${AppConfig.apiBaseUrl}$path'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthException(
          decoded is Map && decoded['error'] != null
              ? decoded['error'].toString()
              : 'Sign-in failed (${response.statusCode}).',
        );
      }
      if (decoded is! Map) {
        throw const AuthException(
          'Invalid response from authentication server.',
        );
      }
      final token = (decoded['token'] ?? decoded['accessToken'])?.toString();
      final rawUser = decoded['user'];
      final user = rawUser is Map ? rawUser : decoded;
      final email = user['email']?.toString();
      final name =
          (user['name'] ?? user['displayName'])?.toString() ??
          _nameFromEmail(email ?? '');
      if (token == null || token.isEmpty || email == null || email.isEmpty) {
        throw const AuthException(
          'Authentication response must include token and user email.',
        );
      }
      return await _persist(
        AuthSession(token: token, email: email, name: name),
      );
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'Cannot reach authentication server. Check your connection and API URL.',
      );
    }
  }

  Future<AuthSession> _saveDemoSession({
    required String email,
    required String name,
  }) {
    // This is a non-production fallback only; no password is ever persisted.
    final value = base64Url.encode(
      utf8.encode('$email:${DateTime.now().microsecondsSinceEpoch}'),
    );
    return _persist(
      AuthSession(token: 'demo.$value', email: email.trim(), name: name),
    );
  }

  Future<AuthSession> _persist(AuthSession session) async {
    await _storage.write(key: _tokenKey, value: session.token);
    await _storage.write(key: _emailKey, value: session.email);
    await _storage.write(key: _nameKey, value: session.name);
    return session;
  }

  Future<void> logout() async {
    if (AppConfig.usesSupabase) {
      await Supabase.instance.client.auth.signOut();
      return;
    }
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _nameKey);
  }

  String _nameFromEmail(String email) {
    final part = email.split('@').first.trim();
    if (part.isEmpty) return 'Store Manager';
    return '${part[0].toUpperCase()}${part.substring(1)}';
  }

  Future<AuthSession> _loginSupabase(String email, String password) async {
    try {
      final response = await Supabase.instance.client.auth
          .signInWithPassword(email: email.trim(), password: password)
          .timeout(_authRequestTimeout);
      final session = response.session;
      final user = response.user;
      if (session == null || user?.email == null) {
        throw const AuthException('Sign-in did not return a valid session.');
      }
      return AuthSession(
        token: session.accessToken,
        email: user!.email!,
        name: _supabaseName(user),
      );
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'Sign-in timed out. Check your connection and Supabase URL, then try again.',
      );
    } catch (e) {
      throw AuthException(_safeAuthMessage(e));
    }
  }

  Future<AuthSession> _registerSupabase(
    String name,
    String email,
    String password,
  ) async {
    try {
      final response = await Supabase.instance.client.auth
          .signUp(
            email: email.trim(),
            password: password,
            data: {'name': name.trim()},
          )
          .timeout(_authRequestTimeout);
      final session = response.session;
      final user = response.user;
      if (user == null) {
        throw const AuthException('Account creation did not return a user.');
      }
      if (session == null) {
        throw const AuthException(
          'Account created. Confirm the verification email, then sign in.',
        );
      }
      return AuthSession(
        token: session.accessToken,
        email: user.email ?? email.trim(),
        name: _supabaseName(user),
      );
    } on TimeoutException {
      throw const AuthException(
        'Account creation timed out. Check your connection and Supabase URL, then try again.',
      );
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(_safeAuthMessage(e));
    }
  }

  String _supabaseName(User user) =>
      user.userMetadata?['name']?.toString().trim().isNotEmpty == true
      ? user.userMetadata!['name'].toString().trim()
      : _nameFromEmail(user.email ?? '');

  String _safeAuthMessage(Object error) {
    final message = error
        .toString()
        .replaceFirst('AuthException(message: ', '')
        .replaceFirst(', statusCode: 400)', '');
    return message.isEmpty
        ? 'Authentication failed. Please try again.'
        : message;
  }
}

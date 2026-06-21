import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Abstract interface ────────────────────────────────────────────────────────
// Swapping to a real API later is a one-file change: provide a different
// concrete implementation and update authRepositoryProvider.

abstract interface class AuthRepository {
  /// Returns true if the user is currently authenticated.
  Future<bool> isAuthenticated();

  /// Persists an authenticated session.
  Future<void> login();

  /// Clears the authenticated session.
  Future<void> logout();
}

// ── SharedPreferences implementation (mock / offline) ─────────────────────────

class SharedPrefsAuthRepository implements AuthRepository {
  static const _kIsAuthenticated = 'isAuthenticated';

  @override
  Future<bool> isAuthenticated() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kIsAuthenticated) ?? false;
  }

  @override
  Future<void> login() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kIsAuthenticated, true);
  }

  @override
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kIsAuthenticated);
  }
}

// ── Provider ──────────────────────────────────────────────────────────────────
// Change this provider to inject a Dio-backed implementation once endpoints
// are ready — no other file needs to change.

final authRepositoryProvider = Provider<AuthRepository>(
  (_) => SharedPrefsAuthRepository(),
);

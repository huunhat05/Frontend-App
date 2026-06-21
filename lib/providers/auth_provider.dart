import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/repositories/auth_repository.dart';

part 'auth_provider.g.dart';

// ── Repository provider ───────────────────────────────────────────────────────
// Moved here from data/repositories/auth_repository.dart so all provider
// declarations live alongside the notifiers that consume them.
// Change this provider to inject a Dio-backed implementation once endpoints
// are ready — no other file needs to change.

final authRepositoryProvider = Provider<AuthRepository>(
  (_) => SharedPrefsAuthRepository(),
);

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Auth state holds a simple bool for isAuthenticated.
/// Loading phase is represented by AsyncLoading automatically.
@riverpod
class AuthNotifier extends _$AuthNotifier {
  @override
  Future<bool> build() async {
    final repo = ref.read(authRepositoryProvider);
    return repo.isAuthenticated();
  }

  Future<void> login() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.login();
    state = const AsyncData(true);
  }

  Future<void> logout() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.logout();
    state = const AsyncData(false);
  }
}

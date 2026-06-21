import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/repositories/auth_repository.dart';

part 'auth_provider.g.dart';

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

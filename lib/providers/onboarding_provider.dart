import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/repositories/onboarding_repository.dart';

part 'onboarding_provider.g.dart';

// ── Repository provider ───────────────────────────────────────────────────────
// Moved here from data/repositories/onboarding_repository.dart so all provider
// declarations live alongside the notifiers that consume them.

final onboardingRepositoryProvider = Provider<OnboardingRepository>(
  (_) => SharedPrefsOnboardingRepository(),
);

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Onboarding state holds a bool for hasCompleted.
/// Loading phase is represented by AsyncLoading automatically.
@riverpod
class OnboardingNotifier extends _$OnboardingNotifier {
  @override
  Future<bool> build() async {
    final repo = ref.read(onboardingRepositoryProvider);
    return repo.hasCompleted();
  }

  Future<void> complete() async {
    final repo = ref.read(onboardingRepositoryProvider);
    await repo.markCompleted();
    state = const AsyncData(true);
  }
}

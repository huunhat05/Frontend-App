import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Abstract interface ────────────────────────────────────────────────────────

abstract interface class OnboardingRepository {
  /// Returns true if the user has completed onboarding.
  Future<bool> hasCompleted();

  /// Persists that onboarding is complete.
  Future<void> markCompleted();
}

// ── SharedPreferences implementation (mock / offline) ─────────────────────────

class SharedPrefsOnboardingRepository implements OnboardingRepository {
  static const _kHasCompleted = 'hasCompletedOnboarding';

  @override
  Future<bool> hasCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kHasCompleted) ?? false;
  }

  @override
  Future<void> markCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kHasCompleted, true);
  }
}

// ── Provider ──────────────────────────────────────────────────────────────────

final onboardingRepositoryProvider = Provider<OnboardingRepository>(
  (_) => SharedPrefsOnboardingRepository(),
);

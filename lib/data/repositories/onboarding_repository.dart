import 'package:shared_preferences/shared_preferences.dart';

abstract interface class OnboardingRepository {
  Future<bool> hasCompleted();

  Future<void> markCompleted();
}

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

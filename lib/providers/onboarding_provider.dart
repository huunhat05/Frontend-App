import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingNotifier extends ChangeNotifier {
  bool _hasCompleted = false;
  bool _isLoading = true;

  bool get hasCompleted => _hasCompleted;
  bool get isLoading => _isLoading;

  OnboardingNotifier() {
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _hasCompleted = prefs.getBool('hasCompletedOnboarding') ?? false;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> complete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasCompletedOnboarding', true);
    _hasCompleted = true;
    notifyListeners();
  }
}

final onboardingProvider =
    ChangeNotifierProvider<OnboardingNotifier>((_) => OnboardingNotifier());

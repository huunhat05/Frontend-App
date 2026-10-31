import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../data/repositories/onboarding_repository.dart';

part 'onboarding_provider.g.dart';

final onboardingRepositoryProvider = Provider<OnboardingRepository>(
  (_) => SharedPrefsOnboardingRepository(),
);

/// State là bool `hasCompleted`; đang tải thì là AsyncLoading.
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

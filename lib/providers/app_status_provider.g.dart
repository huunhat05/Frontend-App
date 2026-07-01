// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_status_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$appStatusNotifierHash() => r'a60474ad390f50bec7d4cad9841ad8f7f6a974bf';

/// Fetches app status (maintenance, update, announcement) from the backend.
///
/// Called once at startup and again whenever the app resumes from background.
/// Network failures resolve to [AppStatus.benign] so the app remains usable
/// even when the status endpoint is unreachable.
///
/// Copied from [AppStatusNotifier].
@ProviderFor(AppStatusNotifier)
final appStatusNotifierProvider =
    AutoDisposeAsyncNotifierProvider<AppStatusNotifier, AppStatus>.internal(
  AppStatusNotifier.new,
  name: r'appStatusNotifierProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$appStatusNotifierHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

typedef _$AppStatusNotifier = AutoDisposeAsyncNotifier<AppStatus>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package

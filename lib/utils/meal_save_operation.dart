import 'dart:convert';
import 'dart:math';

/// One user intent retains its key when a response is lost. Changing the input
/// starts a new intent; a completed intent cannot accidentally be submitted twice.
class MealSaveOperation {
  String? _payload;
  String? _key;
  bool _inFlight = false;
  bool _saved = false;
  bool get saved => _saved;

  Future<void> save({
    required Object payload,
    required Future<void> Function(String key) write,
    Future<void> Function()? refresh,
  }) async {
    if (_inFlight) throw StateError('A meal save is already in progress');
    if (saved) return;
    final encoded = jsonEncode(payload);
    if (_payload != encoded) {
      _payload = encoded;
      final random = Random.secure();
      _key = List.generate(24, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    }
    _inFlight = true;
    try {
      await write(_key!);
      _saved = true;
      // A failed read must never turn a committed write into a failed save.
      try {
        await refresh?.call();
      } catch (_) {
        // The caller invalidates caches before refreshing, allowing a later retry.
      }
    } finally {
      _inFlight = false;
    }
  }
}

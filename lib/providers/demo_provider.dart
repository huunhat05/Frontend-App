import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/demo/demo_store.dart';

// ── Tài khoản demo (xem data/demo/demo_store.dart) ────────────────────────────

/// true khi phiên đăng nhập hiện tại là tài khoản demo. AuthNotifier set giá trị
/// này lúc khởi động (đọc token đã lưu) và khi login/logout. Các repository
/// provider watch nó để chọn Demo* hoặc Dio* repository.
final demoSessionProvider =
    NotifierProvider<DemoSessionNotifier, bool>(DemoSessionNotifier.new);

class DemoSessionNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

/// Dữ liệu giả của phiên demo. invalidate để về lại dữ liệu mẫu (khi logout).
final demoStoreProvider = Provider<DemoStore>((_) => DemoStore());

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/token_storage.dart';

// Khi nào tự hỏi đánh giá: sau khoảnh khắc tích cực (lưu bữa ăn bằng AI), chỉ
// với người đã dùng vài ngày, bỏ qua thì 30 ngày sau mới hỏi lại, đã đánh giá
// thì thôi hẳn. Trạng thái lưu trên máy theo từng email — không cần API riêng.

const _kMinSaves = 3;
const _kMinDaysSinceFirstUse = 2;
const _kSnoozeDays = 30;
const _kDayMs = 86400000;

class _PromptState {
  int firstUseAt;
  int saves;
  int lastPromptAt;
  bool reviewed;

  _PromptState({
    required this.firstUseAt,
    this.saves = 0,
    this.lastPromptAt = 0,
    this.reviewed = false,
  });

  Map<String, dynamic> toJson() => {
        'firstUseAt': firstUseAt,
        'saves': saves,
        'lastPromptAt': lastPromptAt,
        'reviewed': reviewed,
      };

  bool get eligible {
    final now = DateTime.now().millisecondsSinceEpoch;
    return !reviewed &&
        saves >= _kMinSaves &&
        now - firstUseAt >= _kMinDaysSinceFirstUse * _kDayMs &&
        now - lastPromptAt >= _kSnoozeDays * _kDayMs;
  }
}

/// Email đang đăng nhập — chốt trước lời gọi mạng để không ghi nhầm sang tài
/// khoản khác.
Future<String> reviewPromptEmail() async {
  try {
    return await TokenStorage().readUserEmail() ?? 'anon';
  } catch (_) {
    return 'anon';
  }
}

String _key(String email) => 'snaf_review_prompt:$email';

Future<_PromptState> _load(String email) async {
  final fresh = _PromptState(firstUseAt: DateTime.now().millisecondsSinceEpoch);
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(email));
    if (raw == null) return fresh;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return _PromptState(
      firstUseAt: (j['firstUseAt'] as num?)?.toInt() ?? fresh.firstUseAt,
      saves: (j['saves'] as num?)?.toInt() ?? 0,
      lastPromptAt: (j['lastPromptAt'] as num?)?.toInt() ?? 0,
      reviewed: j['reviewed'] == true,
    );
  } catch (_) {
    return fresh;
  }
}

Future<void> _save(String email, _PromptState s) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(email), jsonEncode(s.toJson()));
  } catch (_) {
    // Không lưu được → bỏ qua, lần sau tính lại.
  }
}

/// Cờ "đến lúc hỏi" — ReviewPromptHost mở sheet khi người dùng ở trang chủ.
final ValueNotifier<bool> reviewPromptDue = ValueNotifier(false);

/// Gọi sau khi lưu bữa ăn thành công.
Future<void> recordMealSaved() async {
  final email = await reviewPromptEmail();
  final s = await _load(email);
  s.saves += 1;
  await _save(email, s);
  if (s.eligible) reviewPromptDue.value = true;
}

/// Kiểm tra lại theo tài khoản hiện tại ngay trước khi mời (phòng đổi tài khoản).
Future<bool> isReviewPromptEligible() async =>
    (await _load(await reviewPromptEmail())).eligible;

/// Đăng xuất / đổi tài khoản → bỏ cờ của người trước.
void resetReviewPrompt() => reviewPromptDue.value = false;

/// Đã hiện lời mời (dù bấm "Để sau" hay đóng) → hoãn 30 ngày.
Future<void> markPrompted() async {
  reviewPromptDue.value = false;
  final email = await reviewPromptEmail();
  final s = await _load(email);
  s.lastPromptAt = DateTime.now().millisecondsSinceEpoch;
  await _save(email, s);
}

/// Đã gửi đánh giá (hoặc server báo đã có) → không tự hỏi nữa.
Future<void> markReviewed([String? email]) async {
  reviewPromptDue.value = false;
  final e = email ?? await reviewPromptEmail();
  final s = await _load(e);
  s.reviewed = true;
  await _save(e, s);
}

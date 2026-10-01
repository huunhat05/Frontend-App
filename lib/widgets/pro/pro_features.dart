import 'package:flutter/material.dart';

import '../../data/models/entitlements.dart';

/// 1 dòng trong bảng so sánh Free / Pro.
class ProFeatureRow {
  final IconData icon;
  final String title;
  final String free;
  final String pro;

  /// true = tính năng sắp ra mắt (hiện nhãn "Sắp có").
  final bool soon;

  const ProFeatureRow(this.icon, this.title, this.free, this.pro, {this.soon = false});

  /// Ô "Không" ở cột Free.
  bool get freeLocked => free == '—';
}

/// Bảng so sánh — lấy hạn mức từ [e] nếu có (con số thật của backend), không
/// thì dùng mặc định trong application.yaml.
List<ProFeatureRow> proFeatureRows([Entitlements? e]) {
  final freePhoto = e != null && !e.isPro ? e.photoAnalysis.limit : 3;
  final freeSuggest = e != null && !e.isPro ? e.suggestion.limit : 1;
  final freeCoach = e != null && !e.isPro ? e.coach.limit : 5;
  final freeHistory = e != null && !e.isPro ? e.historyDays : 30;
  final freeCoachHistory = e != null && !e.isPro ? e.coachHistoryDays : 7;
  return [
    ProFeatureRow(Icons.photo_camera_rounded, 'Chụp ảnh phân tích món',
        '$freePhoto lần/ngày', '30 lần/ngày'),
    ProFeatureRow(Icons.restaurant_menu_rounded, 'Gợi ý món bù dinh dưỡng',
        '$freeSuggest lần/ngày', '20 lần/ngày'),
    ProFeatureRow(Icons.forum_rounded, 'Hỏi AI Coach', '$freeCoach tin/ngày', '20 tin/ngày'),
    ProFeatureRow(Icons.history_rounded, 'Nhật ký & thống kê ngày',
        '$freeHistory ngày gần nhất', 'Toàn bộ lịch sử'),
    ProFeatureRow(Icons.chat_bubble_outline_rounded, 'Lịch sử chat AI Coach',
        '$freeCoachHistory ngày', 'Toàn bộ'),
    const ProFeatureRow(Icons.edit_note_rounded, 'Ghi món thủ công, cân nặng, chấm điểm',
        'Không giới hạn', 'Không giới hạn'),
    const ProFeatureRow(Icons.insights_rounded, 'Thống kê tháng/quý, xu hướng cân nặng',
        '—', 'Có', soon: true),
    const ProFeatureRow(Icons.calendar_month_rounded, 'Thực đơn 7 ngày + danh sách đi chợ',
        '—', 'Có', soon: true),
    const ProFeatureRow(Icons.workspace_premium_rounded, 'Huy hiệu Pro', '—', 'Có'),
  ];
}

/// Lợi ích ngắn gọn cho paywall (4 dòng).
const proHighlights = <(IconData, String)>[
  (Icons.photo_camera_rounded, 'Chụp ảnh AI 30 lần/ngày, cả bữa phụ'),
  (Icons.forum_rounded, 'AI Coach & gợi ý món thoải mái hơn'),
  (Icons.history_rounded, 'Xem lại toàn bộ lịch sử ăn uống'),
  (Icons.insights_rounded, 'Thống kê nâng cao, thực đơn 7 ngày (sắp có)'),
];

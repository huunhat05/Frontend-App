import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_colors.dart';
import '../../widgets/neu/neu.dart';

// Static TextStyle cache (GoogleFonts resolve một lần mỗi process).
class _MS {
  static final search = GoogleFonts.inter(fontSize: 14, color: AppColors.textHint);
  static final initial = GoogleFonts.baloo2(
      fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.primary, height: 1.1);
  static final nameUnread = GoogleFonts.inter(
      fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary);
  static final nameRead = GoogleFonts.inter(
      fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.textPrimary);
  static final timeUnread = GoogleFonts.inter(fontSize: 12, color: AppColors.primary);
  static final timeRead = GoogleFonts.inter(fontSize: 12, color: AppColors.textHint);
  static final msgUnread = GoogleFonts.inter(fontSize: 13, color: AppColors.textPrimary);
  static final msgRead = GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary);
}

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  static const _chats = [
    (name: 'Trần Minh Khoa', msg: 'Dự án của bạn rất thú vị!', time: '2p', unread: 2, initial: 'T'),
    (name: 'Lê Thu Hà', msg: 'Bạn có thể gặp nhau vào thứ 5?', time: '15p', unread: 0, initial: 'L'),
    (name: 'Nguyễn Bảo Long', msg: 'Cảm ơn bạn đã chia sẻ 🙌', time: '1h', unread: 0, initial: 'N'),
    (name: 'Phạm Anh Tuấn', msg: 'Mình đã xem pitch deck rồi...', time: '3h', unread: 1, initial: 'P'),
    (name: 'Võ Thị Mai', msg: 'OK, mình sẽ review cho bạn', time: '1n', unread: 0, initial: 'V'),
    (name: 'Đỗ Hùng Cường', msg: 'Investment round đang mở đây!', time: '2n', unread: 0, initial: 'Đ'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Text('Tin nhắn', style: NeuText.heading18),
        actions: [
          NeuIconButton(
            icon: Icons.edit_outlined,
            size: 40,
            iconSize: 20,
            iconColor: AppColors.textPrimary,
            onPressed: () {},
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Column(
        children: [
          // Ô tìm kiếm — vỏ neu lõm.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
            child: NeuInsetShell(
              height: 48,
              main: true,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: AppColors.textHint, size: 18),
                  const SizedBox(width: 8),
                  Text('Tìm kiếm tin nhắn...', style: _MS.search),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              // Bottom padding chừa chỗ cho thanh nav nổi (extendBody).
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 132),
              itemCount: _chats.length,
              // List item đã tự chừa 5px lớp đáy → 7 + 5 = gap 12.
              separatorBuilder: (_, __) => const SizedBox(height: 7),
              itemBuilder: (_, i) => _ChatTile(chat: _chats[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final ({String name, String msg, String time, int unread, String initial}) chat;

  const _ChatTile({required this.chat});

  @override
  Widget build(BuildContext context) {
    final unread = chat.unread > 0;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: NeuCard.listItem(
          child: Row(
            children: [
              // Avatar — khối neu pastel tròn 48.
              Padding(
                padding: const EdgeInsets.only(bottom: NeuDepth.m),
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: neuDeco(
                    NeuTones.pastelPill,
                    r: 24,
                    d: NeuDepth.m,
                    glow: false,
                  ),
                  child: Text(chat.initial, style: _MS.initial),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            chat.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: unread ? _MS.nameUnread : _MS.nameRead,
                          ),
                        ),
                        Text(chat.time, style: unread ? _MS.timeUnread : _MS.timeRead),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            chat.msg,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: unread ? _MS.msgUnread : _MS.msgRead,
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 8),
                          // Badge unread — chip neu S tone primary.
                          NeuChip(
                            tone: NeuTones.primary,
                            radius: 10,
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            child: Text('${chat.unread}', style: NeuText.chip12Ink),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

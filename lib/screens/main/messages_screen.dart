import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_colors.dart';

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
        title: Text('Tin nhắn', style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {},
            color: AppColors.textPrimary,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, color: AppColors.textHint, size: 18),
                  const SizedBox(width: 8),
                  Text('Tìm kiếm tin nhắn...', style: GoogleFonts.inter(fontSize: 14, color: AppColors.textHint)),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: _chats.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 76, endIndent: 20),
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
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      leading: CircleAvatar(
        radius: 26,
        backgroundColor: AppColors.primaryLight,
        child: Text(
          chat.initial,
          style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primary),
        ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              chat.name,
              style: GoogleFonts.inter(fontSize: 15, fontWeight: chat.unread > 0 ? FontWeight.w700 : FontWeight.w500, color: AppColors.textPrimary),
            ),
          ),
          Text(chat.time, style: GoogleFonts.inter(fontSize: 12, color: chat.unread > 0 ? AppColors.primary : AppColors.textHint)),
        ],
      ),
      subtitle: Row(
        children: [
          Expanded(
            child: Text(
              chat.msg,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 13, color: chat.unread > 0 ? AppColors.textPrimary : AppColors.textSecondary),
            ),
          ),
          if (chat.unread > 0)
            Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              child: Center(
                child: Text('${chat.unread}', style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
            ),
        ],
      ),
      onTap: () {},
    );
  }
}

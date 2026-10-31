import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'result_style.dart';

const _kMaxNoteLength = 200;

/// Gợi ý chạm nhanh cho ghi chú — chạm lần nữa để bỏ.
const _kNoteHints = [
  'Ăn một nửa',
  'Phần lớn',
  'Ít đường',
  'Không đường',
  'Chiên/rán',
  'Thêm trứng',
];

/// Ghi chú tách theo dấu phẩy → các mảnh đã trim, bỏ mảnh rỗng.
List<String> _noteParts(String note) =>
    note.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();

/// Thêm/bỏ [hint] trong ghi chú (so khớp không phân biệt hoa thường).
String _toggleHint(String note, String hint) {
  final parts = _noteParts(note);
  final i = parts.indexWhere((p) => p.toLowerCase() == hint.toLowerCase());
  if (i >= 0) {
    parts.removeAt(i);
  } else {
    parts.add(hint);
  }
  return parts.join(', ').characters.take(_kMaxNoteLength).toString();
}

/// Ô ghi chú cho AI trước khi phân tích ảnh, kèm gợi ý chạm nhanh.
class NoteInputCard extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmitted;

  const NoteInputCard({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    // Chiều cao khung theo text scale hệ thống để 3 dòng không tràn ra ngoài.
    const noteLines = 3;
    final lineHeight = MediaQuery.textScalerOf(context).scale(14) * 1.35;
    final shellHeight = lineHeight * noteLines + 40;

    return NeuCard(
      tone: NeuTones.lavenderCard,
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: ResultStyle.purpleGradient,
                ),
                child: const Icon(Icons.edit_note_rounded,
                    size: 20, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Ghi chú cho AI',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: ResultStyle.ink,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.noteBorder,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Không bắt buộc',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.noteLabel,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Ghi những gì ảnh không thể hiện: khẩu phần, cách chế biến, lượng đường, nguyên liệu bị che…',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              height: 1.45,
              color: ResultStyle.muted,
            ),
          ),
          const SizedBox(height: 12),

          // Gợi ý chạm nhanh — chạm lần nữa để bỏ.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final picked =
                  _noteParts(value.text).map((p) => p.toLowerCase()).toSet();
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hint in _kNoteHints)
                    _hintChip(hint, picked.contains(hint.toLowerCase())),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          Stack(
            children: [
              NeuInsetShell(
                main: true,
                height: shellHeight,
                radius: 18,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 26),
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: noteLines,
                  maxLines: noteLines,
                  maxLength: _kMaxNoteLength,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => onSubmitted(),
                  style:
                      GoogleFonts.inter(fontSize: 14, height: 1.35, color: ResultStyle.ink),
                  buildCounter: (_,
                          {required currentLength,
                          required isFocused,
                          maxLength}) =>
                      null,
                  cursorColor: AppColors.violetFocus,
                  decoration: neuBareInputDecoration(
                    hintMaxLines: noteLines,
                    hintText:
                        'VD: tô đặc biệt thêm bò viên, ăn một nửa, trà sữa 50% đường…',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 14,
                      height: 1.35,
                      color: AppColors.lavenderFaint,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 14,
                bottom: 9,
                child: IgnorePointer(
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, value, child) {
                      final length = value.text.characters.length;
                      return Text(
                        '$length/$_kMaxNoteLength',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: length >= _kMaxNoteLength
                              ? AppColors.errorInk
                              : AppColors.lavenderHint,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hintChip(String hint, bool on) {
    return NeuChip(
      selected: on,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      onTap: () {
        final next = _toggleHint(controller.text, hint);
        controller.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            on ? Icons.check_rounded : Icons.add_rounded,
            size: 14,
            color: on ? ResultStyle.accentPurple : AppColors.lavenderMuted,
          ),
          const SizedBox(width: 4),
          Text(
            hint,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: on ? AppColors.violetDusk : AppColors.plumText,
            ),
          ),
        ],
      ),
    );
  }
}

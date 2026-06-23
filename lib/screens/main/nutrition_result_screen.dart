import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../navigation/navigation_types.dart';

// ─── Màu cục bộ cho màn dinh dưỡng ───────────────────────────────────────────

const _kCardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE9D5FF), Color(0xFFFBCFE8)],
);

const _kButtonGradient = LinearGradient(
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
  colors: [Color(0xFFA78BFA), Color(0xFFF0ABFC)],
);

const _kPurpleGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFA78BFA), Color(0xFF818CF8)],
);

// Gradient theo mức đánh giá
const _kGreenGradient = LinearGradient(
  colors: [Color(0xFF34D399), Color(0xFF22C55E)],
);
const _kYellowGradient = LinearGradient(
  colors: [Color(0xFFFCD34D), Color(0xFFFBBF24)],
);
// ─── Màn hình kết quả phân tích dinh dưỡng ────────────────────────────────────

class NutritionResultScreen extends StatelessWidget {
  /// Đường dẫn file ảnh vừa chụp/chọn, truyền từ màn camera.
  final String imagePath;

  const NutritionResultScreen({super.key, required this.imagePath});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final timeStr = DateFormat('HH:mm').format(now);
    final dateStr = DateFormat('dd/MM/yyyy').format(now);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header: thông tin bữa ăn + thumbnail ảnh
              _buildHeader(timeStr, dateStr),
              const SizedBox(height: 14),

              // 2. Tên món
              Text(
                'Cà phê sữa',
                style: GoogleFonts.inter(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 8),

              // 3. Chỉ số sức khỏe
              _buildHealthRow(),
              const SizedBox(height: 20),

              // 4. Card calo & dinh dưỡng
              _buildNutritionCard(),
              const SizedBox(height: 24),

              // 5. Tiêu đề đánh giá + legend
              _buildEvaluationHeader(),
              const SizedBox(height: 16),

              // 6. Các thanh tiến trình chỉ số
              _buildProgressBars(),
              const SizedBox(height: 32),

              // 7. Nút tiếp tục
              _buildContinueButton(context),
            ],
          ),
        ),
      ),
    );
  }

  // ── 1. Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(String timeStr, String dateStr) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Cột trái: nhãn bữa và thời gian
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bữa sáng',
                style: GoogleFonts.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                timeStr,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                dateStr,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),

        // Bên phải: thumbnail ảnh vừa chụp
        Container(
          width: 110,
          height: 140,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFA78BFA).withValues(alpha: 0.45),
              width: 1.5,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Image.file(
              File(imagePath),
              fit: BoxFit.cover,
            ),
          ),
        ),
      ],
    );
  }

  // ── 3. Sức khỏe ──────────────────────────────────────────────────────────────

  Widget _buildHealthRow() {
    return Row(
      children: [
        const Icon(
          Icons.favorite,
          color: Color(0xFFEF4444),
          size: 16,
        ),
        const SizedBox(width: 6),
        Text(
          'Sức khỏe: 5/10',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: const Color(0xFF6B7280),
          ),
        ),
      ],
    );
  }

  // ── 4. Card calo & dinh dưỡng ────────────────────────────────────────────────

  Widget _buildNutritionCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: _kCardGradient,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Calo & dinh dưỡng',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // Trái: thẻ trắng chứa vòng calo
              Expanded(
                flex: 4,
                child: _buildCalorieCard(),
              ),
              const SizedBox(width: 16),

              // Phải: cột 3 chỉ số macro
              Expanded(
                flex: 5,
                child: _buildMacroColumn(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCalorieCard() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFA78BFA).withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Vòng tròn viền gradient + icon bolt
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: _kPurpleGradient,
            ),
            child: const Icon(
              Icons.bolt,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(height: 10),
          // Số calo lớn
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              children: [
                TextSpan(
                  text: '140',
                  style: GoogleFonts.inter(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1F2937),
                  ),
                ),
                TextSpan(
                  text: ' kcal',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Calo',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMacroColumn() {
    const macros = [
      _MacroData(
        label: 'Chất béo',
        value: '4g',
        gradient: _kYellowGradient,
        icon: Icons.water_drop_rounded,
      ),
      _MacroData(
        label: 'Tinh bột',
        value: '18g',
        gradient: _kGreenGradient,
        icon: Icons.grain_rounded,
      ),
      _MacroData(
        label: 'Protein',
        value: '2g',
        gradient: _kYellowGradient,
        icon: Icons.fitness_center_rounded,
      ),
    ];

    return Column(
      children: macros
          .map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildMacroRow(m),
            ),
          )
          .toList(),
    );
  }

  Widget _buildMacroRow(_MacroData m) {
    return Row(
      children: [
        // Icon tròn nhỏ gradient
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: m.gradient,
          ),
          child: Icon(m.icon, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 8),
        // Giá trị + nhãn
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m.value,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1F2937),
              ),
            ),
            Text(
              m.label,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: const Color(0xFF6B7280),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── 5. Đánh giá + legend ─────────────────────────────────────────────────────

  Widget _buildEvaluationHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Đánh giá món ăn',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1F2937),
          ),
        ),
        const SizedBox(height: 10),
        // Legend 3 mức
        Row(
          children: [
            _buildLegendItem(color: const Color(0xFFFBBF24), label: 'Thiếu'),
            const SizedBox(width: 16),
            _buildLegendItem(color: const Color(0xFF22C55E), label: 'Đủ'),
            const SizedBox(width: 16),
            _buildLegendItem(color: const Color(0xFFEF4444), label: 'Thừa'),
          ],
        ),
      ],
    );
  }

  Widget _buildLegendItem({required Color color, required String label}) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: const Color(0xFF6B7280),
          ),
        ),
      ],
    );
  }

  // ── 6. Thanh tiến trình ───────────────────────────────────────────────────────

  Widget _buildProgressBars() {
    // MOCK (1 ly cà phê sữa — đồ uống nhẹ cho bữa sáng):
    // Calo thiếu (35%), Chất béo thiếu (30%), Tinh bột đủ (50%), Protein thiếu (20%)
    const bars = [
      _ProgressData(
        label: 'Calo',
        valueStr: '140 Kcal',
        fill: 0.35,
        gradient: _kYellowGradient,
      ),
      _ProgressData(
        label: 'Chất béo',
        valueStr: '4 g',
        fill: 0.30,
        gradient: _kYellowGradient,
      ),
      _ProgressData(
        label: 'Tinh bột',
        valueStr: '18 g',
        fill: 0.50,
        gradient: _kGreenGradient,
      ),
      _ProgressData(
        label: 'Protein',
        valueStr: '2 g',
        fill: 0.20,
        gradient: _kYellowGradient,
      ),
    ];

    return Column(
      children: bars
          .map(
            (b) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _buildProgressRow(b),
            ),
          )
          .toList(),
    );
  }

  Widget _buildProgressRow(_ProgressData data) {
    return Row(
      children: [
        // Nhãn trái
        SizedBox(
          width: 68,
          child: Text(
            data.label,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF1F2937),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Thanh tiến trình
        Expanded(
          child: LayoutBuilder(
            builder: (_, constraints) {
              final totalWidth = constraints.maxWidth;
              return Stack(
                children: [
                  // Track nền xám nhạt
                  Container(
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  // Fill gradient
                  Container(
                    height: 10,
                    width: totalWidth * data.fill,
                    decoration: BoxDecoration(
                      gradient: data.gradient,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(width: 10),

        // Giá trị bên phải
        SizedBox(
          width: 60,
          child: Text(
            data.valueStr,
            textAlign: TextAlign.right,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1F2937),
            ),
          ),
        ),
      ],
    );
  }

  // ── 7. Nút tiếp tục ──────────────────────────────────────────────────────────

  Widget _buildContinueButton(BuildContext context) {
    return Center(
      child: GestureDetector(
        onTap: () => context.go(AppRoutes.mainHome),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
          decoration: BoxDecoration(
            gradient: _kButtonGradient,
            borderRadius: BorderRadius.circular(50),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFA78BFA).withValues(alpha: 0.35),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Text(
            'Tiếp tục',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Data classes cho macro và thanh tiến trình ───────────────────────────────

class _MacroData {
  final String label;
  final String value;
  final LinearGradient gradient;
  final IconData icon;

  const _MacroData({
    required this.label,
    required this.value,
    required this.gradient,
    required this.icon,
  });
}

class _ProgressData {
  final String label;
  final String valueStr;
  final double fill;
  final LinearGradient gradient;

  const _ProgressData({
    required this.label,
    required this.valueStr,
    required this.fill,
    required this.gradient,
  });
}

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../neu/neu.dart';
import 'home_style.dart';

// ─── Skeleton ─────────────────────────────────────────────────────────────────

class _SkelCard extends StatelessWidget {
  final List<Widget> children;
  const _SkelCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.neuBase,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return Semantics(
      label: 'Đang tải trang chủ',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeSkel(width: w * 0.6, height: 25, radius: 10),
            const SizedBox(height: 6),
            HomeSkel(width: w * 0.75, height: 15, radius: 8),
            kHomeGap,
            const _SkelCard(children: [
              HomeSkel(width: 80, height: 20, radius: 8),
              SizedBox(height: 16),
              Center(child: HomeSkel(width: 176, height: 176, radius: 88)),
              SizedBox(height: 14),
              Center(child: HomeSkel(width: 190, height: 14, radius: 7)),
              SizedBox(height: 14),
              Center(child: HomeSkel(width: 204, height: 32, radius: 16)),
              SizedBox(height: 16),
              HomeSkel(height: 14, radius: 7),
              SizedBox(height: 8),
              HomeSkel(height: 8, radius: 8),
              SizedBox(height: 14),
              HomeSkel(height: 14, radius: 7),
              SizedBox(height: 8),
              HomeSkel(height: 8, radius: 8),
            ]),
            kHomeGap,
            _SkelCard(children: [
              const Row(
                children: [
                  HomeSkel(width: 48, height: 48, radius: 24),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        HomeSkel(width: 100, height: 13, radius: 6),
                        SizedBox(height: 6),
                        HomeSkel(width: 140, height: 20, radius: 8),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    const Expanded(child: HomeSkel(height: 56, radius: 16)),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(flex: 2, child: HomeSkel(height: 56, radius: 20)),
                  SizedBox(width: 12),
                  Expanded(child: HomeSkel(height: 56, radius: 20)),
                ],
              ),
            ]),
            kHomeGap,
            const HomeSkel(height: 190, radius: 24),
          ],
        ),
      ),
    );
  }
}

// ─── Lỗi tải dữ liệu ──────────────────────────────────────────────────────────

class HomeError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const HomeError({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 90, 24, 0),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 40, color: kFaint),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: HS.body),
          const SizedBox(height: 16),
          NeuButton(
            onPressed: onRetry,
            tone: NeuTones.violetPink,
            width: 160,
            height: 46,
            child: Text(
              'Thử lại',
              style: GoogleFonts.baloo2(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: NeuTones.violetPink.onColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


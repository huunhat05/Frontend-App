import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/models/api_response.dart';
import '../../data/models/food_analysis.dart';
import '../../data/models/meal_entry.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/nutrition_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/pro/paywall_sheet.dart';
import '../../utils/debounced_request_runner.dart';
import '../../utils/image_compress.dart';
import '../../utils/picked_image.dart';
import '../../utils/responsive.dart';
import '../../widgets/layout/max_width_box.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/nutrition/meal_score_card.dart';
import '../../widgets/app_toast.dart';

// ─── Màu cục bộ cho màn dinh dưỡng ───────────────────────────────────────────

const _kCardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE9D5FF), Color(0xFFFBCFE8)],
);

const _kPurpleGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFA78BFA), Color(0xFF818CF8)],
);

const _kYellowGradient = LinearGradient(
  colors: [Color(0xFFFCD34D), Color(0xFFFBBF24)],
);
const _kGreenGradient = LinearGradient(
  colors: [Color(0xFF34D399), Color(0xFF22C55E)],
);

const _kInk = Color(0xFF1F2937);
const _kMuted = Color(0xFF6B7280);

const _kMealTypeName = {
  MealType.breakfast: 'Bữa sáng',
  MealType.lunch: 'Bữa trưa',
  MealType.dinner: 'Bữa tối',
  MealType.snack: 'Bữa phụ',
};

/// Suy ra loại bữa mặc định theo giờ local hiện tại.
MealType _defaultMealType(DateTime now) {
  final hour = now.hour;
  if (hour < 10) return MealType.breakfast;
  if (hour < 14) return MealType.lunch;
  if (hour < 17) return MealType.snack;
  return MealType.dinner;
}

// ─── Model chỉnh sửa cục bộ cho một món (trước khi lưu) ──────────────────────

class _EditableItem {
  final String id; // key cục bộ, chỉ dùng cho ListView
  final String name;
  final double? quantity;
  final String? unit;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;

  const _EditableItem({
    required this.id,
    required this.name,
    this.quantity,
    this.unit,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
  });

  factory _EditableItem.fromAnalysis(FoodAnalysisItem item, int index) {
    return _EditableItem(
      id: 'ai_$index',
      name: item.name,
      quantity: item.quantity,
      unit: item.unit,
      calories: item.calories,
      proteinG: item.proteinG,
      fatG: item.fatG,
      carbsG: item.carbsG,
    );
  }

  MealItemInput toInput() => MealItemInput(
        name: name,
        quantity: quantity,
        unit: unit,
        calories: calories,
        proteinG: proteinG,
        fatG: fatG,
        carbsG: carbsG,
      );
}

// ─── Trạng thái màn hình ──────────────────────────────────────────────────────

enum _Status { input, analyzing, error, noFood, success }

const _kMaxNoteLength = 200;

// ─── Màn hình kết quả phân tích dinh dưỡng ────────────────────────────────────

class NutritionResultScreen extends ConsumerStatefulWidget {
  /// Đường dẫn file ảnh vừa chụp/chọn, truyền từ màn camera.
  final String imagePath;

  const NutritionResultScreen({super.key, required this.imagePath});

  @override
  ConsumerState<NutritionResultScreen> createState() =>
      _NutritionResultScreenState();
}

class _NutritionResultScreenState extends ConsumerState<NutritionResultScreen> {
  /// Mở màn → cho user nhập ghi chú trước, bấm "Phân tích" mới gọi AI.
  _Status _status = _Status.input;
  final _noteCtrl = TextEditingController();
  ApiException? _error;
  String? _description;
  String? _imageKey;
  final List<_EditableItem> _items = [];
  int _nextManualId = 0;

  // ── Chấm điểm bữa ăn (AI feature #1) ──────────────────────────────────────
  List<MealFlag> _flags = [];
  String? _comment;
  MealScore? _score;
  bool _scoring = false;
  final _scoreRunner = DebouncedRequestRunner<MealScore?>();

  // ── Chấm lai công thức + AI (contract hybrid-score) ───────────────────────
  // Điểm QUALITY (0-15) AI chấm lúc phân tích ảnh — giữ nguyên, gửi lại khi
  // chấm lại (POST /meals/score) và khi lưu (POST /meals) để QUALITY dùng
  // điểm AI thay vì suy từ flags. null nếu backend cũ/không có.
  int? _aiQuality;

  late MealType _mealType = _defaultMealType(DateTime.now());
  late DateTime _date = DateTime.now();

  bool _saving = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    _scoreRunner.dispose();
    super.dispose();
  }

  /// Gọi lại POST /meals/score (debounce ~400ms) mỗi khi user sửa/xoá/thêm
  /// món hoặc đổi loại bữa — giữ điểm cũ trong lúc chờ, bỏ qua kết quả cũ nếu
  /// đã có thay đổi mới hơn xen vào.
  void _scheduleRescore() {
    if (_items.isEmpty) {
      setState(() {
        _score = null;
        _scoring = false;
      });
      return;
    }
    setState(() => _scoring = true);
    _scoreRunner.schedule(
      request: () {
        final repo = ref.read(nutritionRepositoryProvider);
        return repo.scoreMeal(
          mealType: _mealType,
          items: _items.map((e) => e.toInput()).toList(),
          flags: _flags,
          aiQuality: _aiQuality,
        );
      },
      onResult: (result) {
        if (!mounted) return;
        setState(() {
          _score = result;
          _scoring = false;
        });
      },
      onError: (_, __) {
        if (!mounted) return;
        // Giữ điểm cũ khi rescore lỗi — chỉ tắt chỉ báo loading.
        setState(() => _scoring = false);
      },
    );
  }

  // ── Phân tích ảnh ────────────────────────────────────────────────────────

  Future<void> _analyze() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _status = _Status.analyzing;
      _error = null;
    });

    try {
      final repo = ref.read(nutritionRepositoryProvider);
      final uploadPath = await compressImageForUpload(widget.imagePath);
      final result = await repo.analyzeImage(
        uploadPath,
        note: _noteCtrl.text,
        mealType: _mealType,
      );
      // Cập nhật "còn x lượt" (hồ sơ, trang Pro) — chạy ngầm, không chờ.
      ref.read(entitlementsProvider.notifier).refresh();

      if (!mounted) return;

      if (!result.food) {
        setState(() {
          _status = _Status.noFood;
          _description = result.description;
        });
        return;
      }

      setState(() {
        _status = _Status.success;
        _description = result.description;
        _imageKey = result.imageKey;
        _items
          ..clear()
          ..addAll(
            result.items
                .asMap()
                .entries
                .map((e) => _EditableItem.fromAnalysis(e.value, e.key)),
          );
        _flags = result.flags;
        _comment = result.comment;
        _score = result.score;
        _aiQuality = result.quality;
        _mealType = result.mealType ?? _mealType;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _status = _Status.error;
        _error = e;
      });
      if (e.code == 'ai_daily_limit_exceeded') {
        ref.read(entitlementsProvider.notifier).markExhausted(AiFeature.photo);
        showPaywall(context, PaywallReason.photoLimit);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = _Status.error;
        _error = const ApiException(
          code: 'unknown_error',
          message: 'Có lỗi xảy ra, vui lòng thử lại.',
        );
      });
    }
  }

  // ── Thông báo lỗi thân thiện theo mã lỗi backend ────────────────────────

  String _friendlyErrorMessage(ApiException e) {
    switch (e.code) {
      case 'ai_daily_limit_exceeded':
        return 'Bạn đã dùng hết lượt phân tích AI hôm nay.\nLượt mới có lúc 0h, hoặc nâng cấp Pro để chụp tiếp ngay.';
      case 'invalid_image':
        return 'Ảnh không hợp lệ. Vui lòng chụp lại ảnh khác\n(JPEG/PNG/WEBP, tối đa 8MB).';
      case 'ai_not_configured':
        return 'Tính năng phân tích AI hiện chưa khả dụng.\nVui lòng thử lại sau.';
      case 'ai_analysis_failed':
        return 'AI không thể phân tích ảnh này.\nVui lòng thử lại.';
      case 'network_timeout':
        return 'Kết nối quá hạn — việc phân tích có thể mất một chút thời gian.\nVui lòng thử lại.';
      case 'network_error':
        return 'Không thể kết nối máy chủ, kiểm tra mạng và thử lại.';
      default:
        return e.friendlyMessage;
    }
  }

  // ── Chỉnh sửa danh sách món ──────────────────────────────────────────────

  Future<void> _openItemSheet({_EditableItem? existing}) async {
    final result = await showModalBottomSheet<MealItemInput>(
      context: context,
      isScrollControlled: true,
      constraints: sheetConstraints(context),
      backgroundColor: Colors.transparent,
      builder: (_) => _LocalMealItemSheet(existing: existing),
    );
    if (result == null || !mounted) return;

    setState(() {
      final edited = _EditableItem(
        id: existing?.id ?? 'manual_${_nextManualId++}',
        name: result.name,
        quantity: result.quantity,
        unit: result.unit,
        calories: result.calories,
        proteinG: result.proteinG,
        fatG: result.fatG,
        carbsG: result.carbsG,
      );
      if (existing != null) {
        final index = _items.indexWhere((i) => i.id == existing.id);
        if (index != -1) _items[index] = edited;
      } else {
        _items.add(edited);
      }
    });
    _scheduleRescore();
  }

  void _removeItem(_EditableItem item) {
    setState(() => _items.removeWhere((i) => i.id == item.id));
    _scheduleRescore();
  }

  // ── Chọn ngày ────────────────────────────────────────────────────────────

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
      helpText: 'Chọn ngày ăn',
      cancelText: 'Huỷ',
      confirmText: 'Chọn',
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  // ── Lưu bữa ăn ───────────────────────────────────────────────────────────

  double get _totalCalories => _items.fold(0, (s, i) => s + i.calories);
  double get _totalProtein => _items.fold(0, (s, i) => s + i.proteinG);
  double get _totalFat => _items.fold(0, (s, i) => s + i.fatG);
  double get _totalCarbs => _items.fold(0, (s, i) => s + i.carbsG);

  Future<void> _save() async {
    if (_saving || _items.isEmpty) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(nutritionRepositoryProvider);
      await repo.addMealItems(
        date: _date,
        mealType: _mealType,
        items: _items.map((e) => e.toInput()).toList(),
        source: 'AI',
        imageKey: _imageKey,
        flags: _flags,
        aiQuality: _aiQuality,
      );
      await ref
          .read(nutritionDayNotifierProvider.notifier)
          .refreshIfSelected(_date);

      if (!mounted) return;
      AppToast.success(context, 'Đã lưu bữa ăn');
      context.go(AppRoutes.mainHome);
    } on ApiException catch (e) {
      _showSnack(e.friendlyMessage);
    } catch (_) {
      _showSnack('Có lỗi xảy ra, vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppToast.error(context, message);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: context.isDesktop ? _buildDesktopBody() : _buildMobileBody(),
      ),
    );
  }

  Widget _buildMobileBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderPhoto(),
          const SizedBox(height: 20),
          _buildBody(),
        ],
      ),
    );
  }

  /// Desktop: 2 cột — ảnh (cố định, không cuộn) | phân tích (cuộn).
  Widget _buildDesktopBody() {
    return MaxWidthBox(
      maxWidth: 1100,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 32, 32, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 380, child: _buildHeaderPhoto(size: 380)),
            const SizedBox(width: 40),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 32),
                child: _buildBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderPhoto({double size = 160}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: NeuDepth.s),
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(3),
          decoration: neuDeco(
            NeuTones.lavenderCard,
            r: 20,
            d: NeuDepth.s,
            g: _kCardGradient,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: pickedImage(widget.imagePath, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_status) {
      case _Status.input:
        return _buildNoteInput();
      case _Status.analyzing:
        return _buildAnalyzing();
      case _Status.error:
        return _buildError();
      case _Status.noFood:
        return _buildNoFood();
      case _Status.success:
        return _buildSuccess();
    }
  }

  Widget _buildNoteInput() {
    // Chiều cao khung theo text scale hệ thống để 3 dòng không tràn ra ngoài.
    const noteLines = 3;
    final lineHeight = MediaQuery.textScalerOf(context).scale(14) * 1.3;
    final shellHeight = lineHeight * noteLines + 28;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Label('Ghi chú cho AI (không bắt buộc)'),
        const SizedBox(height: 8),
        NeuInsetShell(
          main: true,
          height: shellHeight,
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: TextField(
            controller: _noteCtrl,
            minLines: noteLines,
            maxLines: noteLines,
            maxLength: _kMaxNoteLength,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _analyze(),
            style: GoogleFonts.inter(fontSize: 14, height: 1.3, color: _kInk),
            buildCounter: (_,
                    {required currentLength, required isFocused, maxLength}) =>
                null,
            cursorColor: const Color(0xFF7B5EA7),
            decoration: neuBareInputDecoration(
              hintMaxLines: noteLines,
              hintText:
                  'VD: tô đặc biệt thêm bò viên, ăn một nửa, trà sữa 50% đường...',
              hintStyle: GoogleFonts.inter(
                fontSize: 14,
                height: 1.3,
                color: const Color(0xFFB8BEC8),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                'Ghi thêm những gì ảnh không thể hiện: khẩu phần, cách chế biến, lượng đường, nguyên liệu bị che...',
                style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
              ),
            ),
            const SizedBox(width: 12),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _noteCtrl,
              builder: (context, value, child) => Text(
                '${value.text.characters.length}/$_kMaxNoteLength',
                style: GoogleFonts.inter(fontSize: 11, color: _kMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: NeuButton(
                onPressed: () => context.pop(),
                tone: NeuTones.secondaryButton,
                height: 52,
                child: const _ButtonLabel('Chụp lại'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: NeuButton(
                onPressed: _analyze,
                tone: NeuTones.violetPink,
                height: 52,
                child: const _ButtonLabel('Phân tích'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAnalyzing() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: _kPurpleGradient,
              ),
              child: const Center(
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 3,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'AI đang phân tích món ăn...',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _kInk,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Việc này có thể mất 5-15 giây.',
              style: GoogleFonts.inter(fontSize: 13, color: _kMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    final message = _error != null
        ? _friendlyErrorMessage(_error!)
        : 'Có lỗi xảy ra, vui lòng thử lại.';
    return Center(
      child: NeuCard(
        tone: NeuTones.lavenderCard,
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFB91C1C),
              size: 40,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _kInk,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: NeuButton(
                    onPressed: () => context.pop(),
                    tone: NeuTones.secondaryButton,
                    height: 50,
                    child: const _ButtonLabel('Chụp lại'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _error?.code == 'ai_daily_limit_exceeded'
                      ? NeuButton(
                          onPressed: () =>
                              showPaywall(context, PaywallReason.photoLimit),
                          tone: NeuTones.violetPink,
                          height: 50,
                          child: const _ButtonLabel('Nâng cấp Pro'),
                        )
                      : NeuButton(
                          onPressed: _analyze,
                          tone: NeuTones.violetPink,
                          height: 50,
                          child: const _ButtonLabel('Thử lại'),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoFood() {
    return Center(
      child: NeuCard(
        tone: NeuTones.lavenderCard,
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_food_rounded,
              color: Color(0xFF9CA3AF),
              size: 40,
            ),
            const SizedBox(height: 14),
            Text(
              'Không nhận diện được món ăn',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _kInk,
              ),
            ),
            if (_description != null && _description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _description!,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13, color: _kMuted),
              ),
            ],
            const SizedBox(height: 22),
            NeuButton(
              onPressed: () => context.pop(),
              tone: NeuTones.violetPink,
              height: 50,
              child: const _ButtonLabel('Chụp lại'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccess() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_description != null && _description!.isNotEmpty) ...[
          Text(
            _description!,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _kInk,
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Bữa + ngày
        _buildMealTypeSelector(),
        _buildScoringHint(),
        const SizedBox(height: 12),
        _buildDateRow(),
        const SizedBox(height: 20),

        // Card tổng calo & dinh dưỡng
        _buildNutritionCard(),
        const SizedBox(height: 20),

        // Chip đặc điểm bữa ăn (flags AI)
        if (_flags.isNotEmpty) ...[
          MealFlagsRow(flags: _flags),
          const SizedBox(height: 16),
        ],

        // Card chấm điểm bữa ăn (AI feature #1) — ẩn nếu chưa có điểm (hồ sơ
        // chưa đủ targets hoặc backend cũ chưa hỗ trợ).
        if (_score != null) ...[
          MealScoreCard(score: _score, comment: _comment, loading: _scoring),
          const SizedBox(height: 20),
        ],

        // Danh sách món
        _buildItemsHeader(),
        const SizedBox(height: 10),
        ..._items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildItemRow(item),
          ),
        ),
        const SizedBox(height: 6),
        _buildAddItemButton(),
        const SizedBox(height: 28),

        _buildSaveButton(),
      ],
    );
  }

  Widget _buildMealTypeSelector() {
    return Row(
      children: MealType.values.map((type) {
        final selected = type == _mealType;
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: NeuChip(
            selected: selected,
            onTap: () {
              setState(() => _mealType = type);
              _scheduleRescore();
            },
            child: Text(
              _kMealTypeName[type]!,
              style: selected ? NeuText.chip12Ink : NeuText.chip12Ink,
            ),
          ),
        );
      }).toList(),
    );
  }

  /// Dòng nhỏ muted dưới selector loại bữa: "Đang chấm theo {bữa} · mức gợi ý
  /// ~{budget} kcal" — chỉ hiện khi đã có điểm và backend trả mealBudgetCalories
  /// (backend cũ không có field này thì ẩn luôn). Đổi loại bữa → rescore →
  /// _score cập nhật → dòng này tự cập nhật theo.
  Widget _buildScoringHint() {
    final budget = _score?.mealBudgetCalories;
    if (budget == null) return const SizedBox.shrink();
    final mealName = _kMealTypeName[_mealType]!;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        'Đang chấm theo $mealName · mức gợi ý ~$budget kcal',
        style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
      ),
    );
  }

  Widget _buildDateRow() {
    final dateStr = DateFormat('dd/MM/yyyy').format(_date);
    return GestureDetector(
      onTap: _pickDate,
      child: Row(
        children: [
          const Icon(Icons.calendar_today_rounded, size: 16, color: _kMuted),
          const SizedBox(width: 8),
          Text(
            dateStr,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: _kInk,
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.keyboard_arrow_down_rounded,
              size: 18, color: _kMuted),
        ],
      ),
    );
  }

  Widget _buildNutritionCard() {
    return NeuCard(
      raised: true,
      tone: NeuTones.lavenderCard,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Calo & dinh dưỡng',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: _kInk,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(flex: 4, child: _buildCalorieCard()),
              const SizedBox(width: 16),
              Expanded(flex: 5, child: _buildMacroColumn()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCalorieCard() {
    return NeuCard(
      radius: 20,
      depth: NeuDepth.m,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: _kPurpleGradient,
            ),
            child: const Icon(Icons.bolt, color: Colors.white, size: 26),
          ),
          const SizedBox(height: 10),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              children: [
                TextSpan(
                  text: _totalCalories.toStringAsFixed(0),
                  style: GoogleFonts.inter(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: _kInk,
                  ),
                ),
                TextSpan(
                  text: ' kcal',
                  style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text('Calo', style: GoogleFonts.inter(fontSize: 12, color: _kMuted)),
        ],
      ),
    );
  }

  Widget _buildMacroColumn() {
    final macros = [
      _MacroData(
        label: 'Chất béo',
        value: '${_totalFat.toStringAsFixed(0)}g',
        gradient: _kYellowGradient,
        icon: Icons.water_drop_rounded,
      ),
      _MacroData(
        label: 'Tinh bột',
        value: '${_totalCarbs.toStringAsFixed(0)}g',
        gradient: _kGreenGradient,
        icon: Icons.grain_rounded,
      ),
      _MacroData(
        label: 'Protein',
        value: '${_totalProtein.toStringAsFixed(0)}g',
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
        Container(
          width: 32,
          height: 32,
          decoration:
              BoxDecoration(shape: BoxShape.circle, gradient: m.gradient),
          child: Icon(m.icon, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m.value,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _kInk,
              ),
            ),
            Text(m.label,
                style: GoogleFonts.inter(fontSize: 11, color: _kMuted)),
          ],
        ),
      ],
    );
  }

  Widget _buildItemsHeader() {
    return Text(
      'Món ăn (${_items.length})',
      style: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: _kInk,
      ),
    );
  }

  Widget _buildItemRow(_EditableItem item) {
    final qtyStr = item.quantity != null
        ? '${_fmtNum(item.quantity!)}${item.unit != null ? ' ${item.unit}' : ''}'
        : (item.unit ?? '');

    return NeuCard.listItem(
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _openItemSheet(existing: item),
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _kInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (qtyStr.isNotEmpty) qtyStr,
                      '${item.calories.toStringAsFixed(0)} kcal',
                    ].join(' · '),
                    style: GoogleFonts.inter(fontSize: 12, color: _kMuted),
                  ),
                ],
              ),
            ),
          ),
          NeuIconButton(
            icon: Icons.delete_outline_rounded,
            size: 38,
            iconSize: 18,
            iconColor: const Color(0xFFB91C1C),
            tone: NeuTones.errorSoft,
            onPressed: () => _removeItem(item),
          ),
        ],
      ),
    );
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  Widget _buildAddItemButton() {
    return NeuButton(
      onPressed: () => _openItemSheet(),
      tone: NeuTones.secondaryButton,
      height: 48,
      depth: NeuDepth.m,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_rounded, color: _kInk, size: 20),
          const SizedBox(width: 6),
          Text(
            'Thêm món',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _kInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton() {
    final enabled = _items.isNotEmpty && !_saving;
    return Center(
      child: NeuButton(
        onPressed: enabled ? _save : null,
        loading: _saving,
        tone: NeuTones.violetPink,
        width: 220,
        height: 54,
        child: Text('Lưu bữa ăn', style: NeuText.button16Ink),
      ),
    );
  }
}

// ─── Bottom sheet chỉnh sửa 1 món (cục bộ, không gọi API) ───────────────────

class _LocalMealItemSheet extends StatefulWidget {
  final _EditableItem? existing;

  const _LocalMealItemSheet({this.existing});

  @override
  State<_LocalMealItemSheet> createState() => _LocalMealItemSheetState();
}

class _LocalMealItemSheetState extends State<_LocalMealItemSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _quantityCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();
  final _caloriesCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    if (item != null) {
      _nameCtrl.text = item.name;
      if (item.quantity != null) {
        _quantityCtrl.text = _fmtNum(item.quantity!);
      }
      _unitCtrl.text = item.unit ?? '';
      _caloriesCtrl.text = _fmtNum(item.calories);
      _proteinCtrl.text = _fmtNum(item.proteinG);
      _fatCtrl.text = _fmtNum(item.fatG);
      _carbsCtrl.text = _fmtNum(item.carbsG);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _quantityCtrl.dispose();
    _unitCtrl.dispose();
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    _fatCtrl.dispose();
    _carbsCtrl.dispose();
    super.dispose();
  }

  static String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  String? _macroValidator(String? v, double max) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Bắt buộc';
    final n = double.tryParse(t.replaceAll(',', '.'));
    if (n == null) return 'Không hợp lệ';
    if (n < 0 || n > max) return '0 – ${max.toStringAsFixed(0)}';
    return null;
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final quantityText = _quantityCtrl.text.trim().replaceAll(',', '.');
    final unitText = _unitCtrl.text.trim();
    final input = MealItemInput(
      name: _nameCtrl.text.trim(),
      quantity: quantityText.isEmpty ? null : double.parse(quantityText),
      unit: unitText.isEmpty ? null : unitText,
      calories: double.parse(_caloriesCtrl.text.trim().replaceAll(',', '.')),
      proteinG: double.parse(_proteinCtrl.text.trim().replaceAll(',', '.')),
      fatG: double.parse(_fatCtrl.text.trim().replaceAll(',', '.')),
      carbsG: double.parse(_carbsCtrl.text.trim().replaceAll(',', '.')),
    );
    Navigator.of(context).pop(input);
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5E7EB),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    _isEdit ? 'Sửa món' : 'Thêm món',
                    style: GoogleFonts.baloo2(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _kInk,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _Label('Tên món'),
                  const SizedBox(height: 6),
                  NeuTextField(
                    hint: 'Phở bò',
                    controller: _nameCtrl,
                    main: true,
                    textInputAction: TextInputAction.next,
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return 'Bắt buộc';
                      if (t.length > 150) return 'Tối đa 150 ký tự';
                      return null;
                    },
                    style: GoogleFonts.inter(fontSize: 14, color: _kInk),
                    hintStyle: GoogleFonts.inter(
                        fontSize: 14, color: const Color(0xFFB8BEC8)),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Số lượng'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '1',
                              controller: _quantityCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) {
                                final t = (v ?? '').trim();
                                if (t.isEmpty) return null;
                                final n =
                                    double.tryParse(t.replaceAll(',', '.'));
                                if (n == null) return 'Không hợp lệ';
                                if (n <= 0 || n > 10000) return '0 < x ≤ 10000';
                                return null;
                              },
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Đơn vị'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: 'tô, đĩa, ly...',
                              controller: _unitCtrl,
                              main: true,
                              textInputAction: TextInputAction.next,
                              validator: (v) {
                                final t = (v ?? '').trim();
                                if (t.length > 20) return 'Tối đa 20 ký tự';
                                return null;
                              },
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Calo (kcal)'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '450',
                              controller: _caloriesCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) => _macroValidator(v, 5000),
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Protein (g)'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '25',
                              controller: _proteinCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) => _macroValidator(v, 1000),
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Chất béo (g)'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '12',
                              controller: _fatCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.next,
                              validator: (v) => _macroValidator(v, 1000),
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _Label('Tinh bột (g)'),
                            const SizedBox(height: 6),
                            NeuTextField(
                              hint: '60',
                              controller: _carbsCtrl,
                              main: true,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              textInputAction: TextInputAction.done,
                              validator: (v) => _macroValidator(v, 1000),
                              style:
                                  GoogleFonts.inter(fontSize: 14, color: _kInk),
                              hintStyle: GoogleFonts.inter(
                                  fontSize: 14, color: const Color(0xFFB8BEC8)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  NeuButton(
                    onPressed: _submit,
                    tone: NeuTones.violetPink,
                    height: 52,
                    child: Text(_isEdit ? 'Lưu thay đổi' : 'Thêm món',
                        style: NeuText.button16Ink),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nhãn nút 1 dòng: tự thu nhỏ thay vì xuống dòng khi text scale lớn.
class _ButtonLabel extends StatelessWidget {
  final String text;
  const _ButtonLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, maxLines: 1, style: NeuText.button16Ink),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF4B5563),
      ),
    );
  }
}

// ─── Data class cho macro ─────────────────────────────────────────────────────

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

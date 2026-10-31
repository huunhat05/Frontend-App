import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snaf/data/models/api_response.dart';
import 'package:snaf/data/models/food_analysis.dart';
import 'package:snaf/data/models/meal_entry.dart';
import 'package:snaf/data/repositories/nutrition_repository.dart';
import 'package:snaf/providers/analysis_job_provider.dart';
import 'package:snaf/providers/auth_provider.dart';
import 'package:snaf/providers/nutrition_actions.dart';
import 'package:snaf/providers/nutrition_provider.dart';
import 'package:snaf/providers/nutrition_result_provider.dart';

class _FakeRepo implements NutritionRepository {
  final adds = <Map<String, Object?>>[];
  final scores = <List<MealItemInput>>[];
  final addResults = <Object?>[]; // Object lỗi -> ném; null -> thành công
  Completer<void>? addGate;

  @override
  Future<MealEntry> addMealItems({
    required DateTime date,
    required MealType mealType,
    String? eatenTime,
    String? note,
    required List<MealItemInput> items,
    String? source,
    String? imageKey,
    List<MealFlag> flags = const [],
    int? aiQuality,
    String? idempotencyKey,
  }) async {
    adds.add({
      'key': idempotencyKey,
      'mealType': mealType,
      'items': items.length,
      'imageKey': imageKey,
      'aiQuality': aiQuality,
      'source': source,
    });
    if (addGate != null) await addGate!.future;
    if (addResults.isNotEmpty) {
      final r = addResults.removeAt(0);
      if (r != null) throw r;
    }
    return MealEntry(
      type: mealType, name: 'x', calories: 0, fatG: 0, carbsG: 0, proteinG: 0, isFilled: true);
  }

  @override
  Future<MealScore?> scoreMeal({
    required MealType mealType,
    required List<MealItemInput> items,
    List<MealFlag>? flags,
    int? aiQuality,
  }) async {
    scores.add(items);
    return MealScore(value: 70 + items.length, grade: MealGrade.b);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Không làm mới Home/lịch (cần repo khác); addMealItems vẫn đi qua repo giả.
class _Actions extends NutritionActions {
  _Actions(super.ref);

  @override
  Future<void> refreshAfterChange(DateTime date) async {}
}

/// Job nền giả: test tự đặt trạng thái thay vì chạy upload/AI thật.
class _FakeJob extends AnalysisJobNotifier {
  final starts = <String>[];

  @override
  void start({
    required String imagePath,
    required String note,
    required MealType mealType,
  }) {
    starts.add('$imagePath|$note|${mealType.apiValue}');
    state = AnalysisJob(
      id: starts.length,
      imagePath: imagePath,
      note: note,
      mealType: mealType,
      status: AnalysisStatus.analyzing,
      startedAt: DateTime(2026, 1, 1),
    );
  }

  void put(AnalysisJob? job) => state = job;
}

AnalysisJob _job(
  int id, {
  String path = '/p.jpg',
  AnalysisStatus status = AnalysisStatus.analyzing,
  FoodAnalysisResult? result,
  ApiException? error,
}) =>
    AnalysisJob(
      id: id,
      imagePath: path,
      note: 'n',
      mealType: MealType.dinner,
      status: status,
      startedAt: DateTime(2026, 1, 1),
      result: result,
      error: error,
    );

const _item1 = FoodAnalysisItem(
    name: 'Cơm', quantity: 1, unit: 'chén', calories: 200, proteinG: 4, fatG: 1, carbsG: 45);
const _item2 = FoodAnalysisItem(
    name: 'Gà', calories: 300, proteinG: 30, fatG: 10, carbsG: 0);

const _okResult = FoodAnalysisResult(
  food: true,
  description: 'Cơm gà',
  imageKey: 'img_1',
  items: [_item1, _item2],
  flags: [MealFlag.vegetables],
  comment: 'Ngon',
  mealType: MealType.lunch,
  score: MealScore(value: 80, grade: MealGrade.b),
  quality: 12,
);

void main() {
  late _FakeRepo repo;
  late ProviderContainer c;
  late _FakeJob fakeJob;
  late List<NutritionResultEvent> events;
  late ProviderSubscription<NutritionResultState> sub;

  const path = '/p.jpg';

  NutritionResultState s() => sub.read();
  NutritionResultNotifier flow() => c.read(nutritionResultProvider(path).notifier);

  void start({String? imagePath = path, AnalysisJob? initialJob}) {
    events = [];
    fakeJob = _FakeJob();
    c = ProviderContainer(overrides: [
      nutritionRepositoryProvider.overrideWithValue(repo),
      nutritionActionsProvider.overrideWith(_Actions.new),
      analysisJobProvider.overrideWith(() => fakeJob),
    ]);
    addTearDown(c.dispose);
    if (initialJob != null) c.read(analysisJobProvider); // khởi tạo job fake
    if (initialJob != null) fakeJob.put(initialJob);
    sub = c.listen(nutritionResultProvider(imagePath), (prev, next) {
      if (next.event != null && next.eventSeq != prev?.eventSeq) events.add(next.event!);
    });
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    repo = _FakeRepo();
  });

  test('phan tich thanh cong -> trang thai success, nap mon/diem/loai bua', () {
    start();
    expect(s().status, ResultStatus.input);
    flow().analyze('ghi chu');
    expect(fakeJob.starts, ['/p.jpg|ghi chu|${s().mealType.apiValue}']);
    expect(s().status, ResultStatus.analyzing);

    fakeJob.put(_job(1, status: AnalysisStatus.success, result: _okResult));
    expect(s().status, ResultStatus.success);
    expect(s().items.map((e) => e.name), ['Cơm', 'Gà']);
    expect(s().items.first.id, 'ai_0');
    expect(s().description, 'Cơm gà');
    expect(s().mealType, MealType.lunch);
    expect(s().score!.value, 80);
    expect(s().totalCalories, 500);
    expect(s().totalProtein, 34);
    // pill thôi nhắc
    expect(c.read(analysisJobProvider)!.seen, isTrue);
  });

  test('job loi duoc phan tich: Thu lai dung lai anh + ghi chu cua job', () {
    start(initialJob: _job(1, status: AnalysisStatus.error));
    expect(s().status, ResultStatus.error);
    flow().analyze('bo qua');
    expect(fakeJob.starts, ['/p.jpg|n|dinner'.replaceAll('dinner', MealType.dinner.apiValue)]);
  });

  test('noFood -> trang thai noFood; restoreToInput tra anh ve buoc nhap', () {
    start();
    fakeJob.put(_job(1, status: AnalysisStatus.noFood, result: const FoodAnalysisResult(
        food: false, description: 'ban trong')));
    expect(s().status, ResultStatus.noFood);
    expect(s().items, isEmpty);

    final note = flow().restoreToInput();
    expect(note, 'n');
    expect(c.read(analysisJobProvider), isNull);
    expect(s().status, ResultStatus.input);
    expect(s().localPath, path);
    expect(flow().restoreToInput(), isNull);
  });

  test('anh moi khac anh cua job -> job cu bi bo qua (input)', () {
    start(initialJob: _job(1, path: '/other.jpg', status: AnalysisStatus.success, result: _okResult));
    expect(s().usingJob, isFalse);
    expect(s().status, ResultStatus.input);
    expect(s().items, isEmpty);
    flow().analyze('moi');
    expect(fakeJob.starts.single.startsWith('/p.jpg|moi|'), isTrue);
  });

  test('ma loi phan tich -> thong bao than thien', () {
    ApiException e(String code) => ApiException(code: code, message: 'raw');
    expect(friendlyAnalysisError(e('ai_daily_limit_exceeded')),
        startsWith('Bạn đã dùng hết lượt phân tích AI hôm nay.'));
    expect(friendlyAnalysisError(e('invalid_image')), startsWith('Ảnh không hợp lệ.'));
    expect(friendlyAnalysisError(e('ai_not_configured')),
        startsWith('Tính năng phân tích AI hiện chưa khả dụng.'));
    expect(friendlyAnalysisError(e('ai_analysis_failed')),
        startsWith('AI không thể phân tích ảnh này.'));
    expect(friendlyAnalysisError(e('network_timeout')), startsWith('Kết nối quá hạn'));
    expect(friendlyAnalysisError(e('network_error')), isNotEmpty);
    expect(friendlyAnalysisError(e('whatever')), 'raw');
    expect(
      friendlyAnalysisError(const ApiException(
          code: 'validation_error', message: 'm', fieldErrors: {'a': 'x', 'b': 'y'})),
      'x\ny',
    );
  });

  test('het luot -> phat su kien paywall dung mot lan cho moi job', () {
    start();
    final limit = _job(1,
        status: AnalysisStatus.error,
        error: const ApiException(code: 'ai_daily_limit_exceeded', message: 'm'));
    fakeJob.put(limit);
    expect(events, [NutritionResultEvent.paywall]);
    flow().onJobSettled();
    fakeJob.put(limit); // cùng job (đổi seen) không bắn lại
    expect(events, [NutritionResultEvent.paywall]);
    fakeJob.put(_job(2,
        status: AnalysisStatus.error,
        error: const ApiException(code: 'ai_daily_limit_exceeded', message: 'm')));
    expect(events, [NutritionResultEvent.paywall, NutritionResultEvent.paywall]);
  });

  group('chinh sua mon', () {
    setUp(() {});

    test('sua / them / xoa cap nhat tong va chay lai cham diem (debounce)', () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      expect(s().items.length, 2);

      flow().upsertItem(
        const MealItemInput(name: 'Cơm to', calories: 400, proteinG: 8, fatG: 2, carbsG: 90),
        existingId: 'ai_0',
      );
      expect(s().items.first.name, 'Cơm to');
      expect(s().totalCalories, 700);
      expect(s().scoring, isTrue);

      flow().upsertItem(
          const MealItemInput(name: 'Rau', calories: 20, proteinG: 1, fatG: 0, carbsG: 3));
      expect(s().items.last.id, 'manual_0');
      expect(s().items.length, 3);
      expect(s().totalCalories, 720);

      flow().removeItem('ai_1');
      expect(s().items.map((e) => e.name), ['Cơm to', 'Rau']);
      expect(s().totalCalories, 420);

      await Future<void>.delayed(const Duration(milliseconds: 500));
      // debounce: chỉ request cuối chạy, kết quả cuối được áp dụng
      expect(repo.scores.length, 1);
      expect(repo.scores.single.length, 2);
      expect(s().scoring, isFalse);
      expect(s().score!.value, 72);
    });

    test('xoa het mon -> diem null ngay lap tuc, khong cham lai', () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      flow().removeItem('ai_0');  // còn 1 món -> lên lịch chậm lại
      flow().removeItem('ai_1');
      expect(s().items, isEmpty);
      expect(s().score, isNull);
      expect(s().scoring, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(repo.scores, isEmpty);
      expect(s().score, isNull);
    });

    test('doi loai bua cham lai theo loai bua moi; doi ngay chi doi ngay', () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      flow().setMealType(MealType.snack);
      expect(s().mealType, MealType.snack);
      expect(s().scoring, isTrue);
      final d = DateTime(2026, 5, 6);
      flow().setDate(d);
      expect(s().date, d);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(repo.scores.length, 1);
    });
  });

  group('luu bua an', () {
    test('loi -> thu lai dung cung idempotency key; thanh cong -> su kien saved, xoa job',
        () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      repo.addResults.addAll([
        const ApiException(code: 'network_error', message: 'mất mạng'),
        null,
      ]);

      await flow().save();
      expect(events, [NutritionResultEvent.saveFailed]);
      expect(s().eventMessage, 'mất mạng');
      expect(s().saving, isFalse);
      expect(s().saved, isFalse);

      await flow().save();
      expect(repo.adds.length, 2);
      expect(repo.adds[1]['key'], repo.adds[0]['key']);
      expect(repo.adds[0]['imageKey'], 'img_1');
      expect(repo.adds[0]['aiQuality'], 12);
      expect(repo.adds[0]['source'], 'AI');
      expect(repo.adds[0]['mealType'], MealType.lunch);
      expect(events.last, NutritionResultEvent.saved);
      expect(s().saved, isTrue);
      expect(s().status, ResultStatus.success);
      expect(flow().saved, isTrue);
      expect(c.read(analysisJobProvider), isNull);

      // Đã lưu → bấm lại không gọi API nữa.
      await flow().save();
      expect(repo.adds.length, 2);
    });

    test('loi khong phai ApiException -> thong bao chung', () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      repo.addResults.add(StateError('boom'));
      await flow().save();
      expect(events, [NutritionResultEvent.saveFailed]);
      expect(s().eventMessage, 'Có lỗi xảy ra, vui lòng thử lại.');
    });

    test('sua noi dung giua hai lan luu -> key moi', () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      repo.addResults.addAll([StateError('x'), null]);
      await flow().save();
      flow().removeItem('ai_1');
      await flow().save();
      expect(repo.adds[1]['key'], isNot(repo.adds[0]['key']));
    });

    test('job moi thanh cong sau khi luu xong -> khoi tao lai, luu voi key moi', () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      await flow().save();
      expect(s().saved, isTrue);
      fakeJob.put(_job(2, status: AnalysisStatus.success, result: _okResult));
      expect(s().saved, isFalse);
      await flow().save();
      expect(repo.adds.length, 2);
      expect(repo.adds[1]['key'], isNot(repo.adds[0]['key']));
    });

    test('khong co mon -> khong luu', () async {
      start();
      await flow().save();
      expect(repo.adds, isEmpty);
    });

    test('phien dang nhap doi giua luc luu -> bo qua ket qua cu', () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      repo.addGate = Completer<void>();
      final f = flow().save();
      await Future<void>.delayed(Duration.zero);
      expect(s().saving, isTrue);
      c.read(tokenStorageProvider).beginSession();
      repo.addGate!.complete();
      await f;
      expect(events, isEmpty);
      expect(s().saved, isFalse);
      expect(s().saving, isFalse);
      expect(c.read(analysisJobProvider), isNotNull);
    });

    test('dispose giua luc luu khong nem loi va khong phat su kien', () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      repo.addGate = Completer<void>();
      final f = flow().save();
      await Future<void>.delayed(Duration.zero);
      sub.close();
      c.invalidate(nutritionResultProvider(path));
      await Future<void>.delayed(Duration.zero);
      repo.addGate!.complete();
      await f;
      expect(events, isEmpty);
      expect(c.read(analysisJobProvider), isNotNull);
    });
  });

  group('session cu / dispose', () {
    test('ket qua job cu bi thay boi job moi: chi job hien tai duoc nap', () {
      start();
      fakeJob.put(_job(2, status: AnalysisStatus.success, result: _okResult));
      expect(s().items.length, 2);
      // Job cũ (id 1) không bao giờ được nạp lại khi đã nạp job 2.
      fakeJob.put(_job(2, status: AnalysisStatus.success, result: _okResult));
      flow().removeItem('ai_0');
      fakeJob.put(_job(2, status: AnalysisStatus.success, result: _okResult));
      expect(s().items.length, 1); // cùng id -> không nạp lại, giữ chỉnh sửa
    });

    test('dispose giua luc phan tich an toan, job van chay', () async {
      start();
      flow().analyze('x');
      expect(s().status, ResultStatus.analyzing);
      sub.close();
      c.invalidate(nutritionResultProvider(path));
      await Future<void>.delayed(Duration.zero);
      // Job hoàn tất sau khi màn đã đóng: không lỗi.
      fakeJob.put(_job(1, status: AnalysisStatus.success, result: _okResult));
      expect(c.read(analysisJobProvider)!.status, AnalysisStatus.success);
    });

    test('dispose khi dang cho cham diem khong nem loi', () async {
      start(initialJob: _job(1, status: AnalysisStatus.success, result: _okResult));
      flow().removeItem('ai_0');
      sub.close();
      c.invalidate(nutritionResultProvider(path));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(repo.scores, isEmpty);
    });
  });
}

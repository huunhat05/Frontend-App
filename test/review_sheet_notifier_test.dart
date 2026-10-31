import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snaf/constants/app_messages.dart';
import 'package:snaf/data/models/api_response.dart';
import 'package:snaf/data/models/app_review.dart';
import 'package:snaf/data/repositories/review_repository.dart';
import 'package:snaf/providers/review_provider.dart';
import 'package:snaf/providers/review_sheet_provider.dart';

class _FakeRepo implements ReviewRepository {
  AppReview? mine;
  Object? mineError;
  Completer<void>? mineGate;
  int mineCalls = 0;
  AppReview? submitResult;
  Object? submitError;
  Completer<void>? gate;
  void Function()? onSubmit;
  int submits = 0;
  String? uploaded;

  @override
  Future<AppReview?> getMine() async {
    mineCalls++;
    if (mineGate != null) await mineGate!.future;
    if (mineError != null) throw mineError!;
    return mine;
  }

  @override
  Future<ReviewImage> uploadImage(String path) async {
    uploaded = path;
    return const ReviewImage(key: 'tmp/1');
  }

  @override
  Future<AppReview?> submit({
    required int rating,
    required String comment,
    required List<String> imageKeys,
  }) async {
    submits++;
    onSubmit?.call();
    if (gate != null) await gate!.future;
    if (submitError != null) throw submitError!;
    return submitResult;
  }
}


/// Cache đánh giá không phụ thuộc auth.
class _StubMyReview extends MyReviewNotifier {
  _StubMyReview(this.repo);
  final _FakeRepo repo;

  @override
  Future<AppReview?> build() => repo.getMine();
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<bool> _reviewedFlag(String email) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString('snaf_review_prompt:$email');
  return raw != null && raw.contains('"reviewed":true');
}

void main() {
  late _FakeRepo repo;
  late ProviderContainer container;
  late ProviderSubscription<ReviewSheetState> sub;

  void start() {
    container = ProviderContainer(overrides: [
      reviewRepositoryProvider.overrideWithValue(repo),
      myReviewProvider.overrideWith(() => _StubMyReview(repo)),
    ]);
    addTearDown(container.dispose);
    sub = container.listen(reviewSheetProvider, (_, __) {});
  }

  ReviewSheetNotifier notifier() => container.read(reviewSheetProvider.notifier);

  Future<ReviewSubmitResult> submit({int rating = 5, String comment = 'Tot', List<String> keys = const []}) =>
      notifier().submit(rating: rating, comment: comment, imageKeys: keys);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'snaf_user_email': 'a@x.com'});
    repo = _FakeRepo();
  });

  group('submit', () {
    test('thanh cong: ghi cache bang danh gia server tra ve, danh dau da danh gia', () async {
      repo.submitResult = const AppReview(rating: 4, comment: 'Server');
      start();
      await container.read(myReviewProvider.future);
      final r = await submit(rating: 4);
      expect(r.status, ReviewSubmitStatus.sent);
      expect(container.read(myReviewProvider).value?.comment, 'Server');
      expect(sub.read().sending, isFalse);
      await _settle();
      expect(await _reviewedFlag('a@x.com'), isTrue);
    });

    test('server khong tra lai danh gia: tu dung tu du lieu da gui', () async {
      start();
      await container.read(myReviewProvider.future);
      final r = await submit(rating: 3, comment: '', keys: ['tmp/a', 'tmp/b']);
      expect(r.status, ReviewSubmitStatus.sent);
      final cached = container.read(myReviewProvider).value!;
      expect(cached.rating, 3);
      expect(cached.comment, isNull);
      expect(cached.images.map((i) => i.key), ['tmp/a', 'tmp/b']);
    });

    test('comment khong rong duoc giu trong cache du phong', () async {
      start();
      await container.read(myReviewProvider.future);
      await submit(comment: 'Hay');
      expect(container.read(myReviewProvider).value?.comment, 'Hay');
    });

    test('ApiException: failed voi friendlyMessage, cache khong doi', () async {
      repo.submitError = const ApiException(code: 'x', message: 'Loi server');
      start();
      await container.read(myReviewProvider.future);
      final r = await submit();
      expect(r.status, ReviewSubmitStatus.failed);
      expect(r.message, 'Loi server');
      expect(container.read(myReviewProvider).value, isNull);
      expect(sub.read().sending, isFalse);
      await _settle();
      expect(await _reviewedFlag('a@x.com'), isFalse);
    });

    test('loi bat ky: failed voi genericError', () async {
      repo.submitError = StateError('boom');
      start();
      final r = await submit();
      expect(r.status, ReviewSubmitStatus.failed);
      expect(r.message, AppMessages.genericError);
      expect(sub.read().sending, isFalse);
    });

    test('doi tai khoan trong luc gui: ignored, khong ghi cache, khong danh dau', () async {
      repo.onSubmit = () => FlutterSecureStorage.setMockInitialValues({'snaf_user_email': 'b@x.com'});
      start();
      await container.read(myReviewProvider.future);
      final r = await submit();
      expect(r.status, ReviewSubmitStatus.ignored);
      expect(container.read(myReviewProvider).value, isNull);
      expect(sub.read().sending, isFalse);
      await _settle();
      expect(await _reviewedFlag('a@x.com'), isFalse);
      expect(await _reviewedFlag('b@x.com'), isFalse);
    });

    test('bam hai lan khi dang gui: lan hai ignored, chi gui mot lan', () async {
      final gate = Completer<void>();
      repo.gate = gate;
      start();
      final first = submit();
      await _settle();
      expect(sub.read().sending, isTrue);
      final second = await submit();
      expect(second.status, ReviewSubmitStatus.ignored);
      gate.complete();
      expect((await first).status, ReviewSubmitStatus.sent);
      expect(repo.submits, 1);
    });

    test('sheet dong giua chung: van gui xong, ghi cache va tra ket qua', () async {
      final gate = Completer<void>();
      repo.gate = gate;
      start();
      await container.read(myReviewProvider.future);
      final f = submit(rating: 5);
      await _settle();
      sub.close();
      await _settle(); // autoDispose
      gate.complete();
      final r = await f;
      expect(r.status, ReviewSubmitStatus.sent);
      expect(container.read(myReviewProvider).value?.rating, 5);
    });
  });

  group('loadExisting', () {
    test('co danh gia cu: loaded, danh dau da danh gia', () async {
      repo.mine = const AppReview(rating: 2, comment: 'Cu');
      start();
      final r = await notifier().loadExisting(retry: false);
      expect(r!.ok, isTrue);
      expect(r.review?.rating, 2);
      await _settle();
      expect(await _reviewedFlag('a@x.com'), isTrue);
    });

    test('chua danh gia: loaded(null), khong danh dau', () async {
      start();
      final r = await notifier().loadExisting(retry: false);
      expect(r!.ok, isTrue);
      expect(r.review, isNull);
      await _settle();
      expect(await _reviewedFlag('a@x.com'), isFalse);
    });

    test('loi tai: failed', () async {
      repo.mineError = StateError('net');
      start();
      final r = await notifier().loadExisting(retry: false);
      expect(r!.ok, isFalse);
      expect(r.review, isNull);
    });

    test('retry: invalidate cache va goi lai API', () async {
      repo.mineError = StateError('net');
      start();
      await notifier().loadExisting(retry: false);
      final before = repo.mineCalls;
      repo.mineError = null;
      repo.mine = const AppReview(rating: 5);
      final r = await notifier().loadExisting(retry: true);
      expect(repo.mineCalls, greaterThan(before));
      expect(r!.ok, isTrue);
      expect(r.review?.rating, 5);
    });

    test('sheet dong giua chung: tra null', () async {
      final gate = Completer<void>();
      repo.mineGate = gate;
      start();
      final f = notifier().loadExisting(retry: false);
      await _settle();
      sub.close();
      await _settle(); // autoDispose
      gate.complete();
      expect(await f, isNull);
    });
  });

  test('uploadImage uy quyen cho repository', () async {
    start();
    final img = await notifier().uploadImage('/tmp/a.jpg');
    expect(img.key, 'tmp/1');
    expect(repo.uploaded, '/tmp/a.jpg');
  });
}

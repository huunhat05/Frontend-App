import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/data/api_client.dart';
import 'package:snaf/data/token_storage.dart';
import 'package:snaf/utils/maintenance_helpers.dart';

/// Adapter giả: trả (hoặc ném) theo path, không có network thật.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions o) handler;
  final List<String> paths = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    paths.add(options.path);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Map<String, dynamic> body) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );

DioException _dioErr(int? status, {DioExceptionType? type, dynamic data}) {
  final ro = RequestOptions(path: '/auth/refresh');
  return DioException(
    requestOptions: ro,
    type: type ?? DioExceptionType.badResponse,
    response: status == null
        ? null
        : Response(requestOptions: ro, statusCode: status, data: data),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('classifyRefreshError', () {
    test('network / timeout (no response) -> network', () {
      expect(classifyRefreshError(_dioErr(null, type: DioExceptionType.connectionError)),
          RefreshOutcome.network);
      expect(classifyRefreshError(_dioErr(null, type: DioExceptionType.receiveTimeout)),
          RefreshOutcome.network);
    });
    test('5xx incl. 503 maintenance -> network', () {
      expect(classifyRefreshError(_dioErr(500)), RefreshOutcome.network);
      expect(classifyRefreshError(_dioErr(503, data: {'code': 'maintenance'})),
          RefreshOutcome.network);
    });
    test('400/401/403 -> invalid', () {
      for (final s in [400, 401, 403]) {
        expect(classifyRefreshError(_dioErr(s)), RefreshOutcome.invalid);
      }
    });
    test('other 4xx (408/429) -> network (keep session)', () {
      expect(classifyRefreshError(_dioErr(429)), RefreshOutcome.network);
      expect(classifyRefreshError(_dioErr(408)), RefreshOutcome.network);
    });
  });

  group('classifyRefreshSuccess', () {
    Future<void> noSave(String a, String r) async {}
    test('success body saves tokens', () async {
      String? saved;
      final r = await classifyRefreshSuccess(
        {'code': 'success', 'result': {'accessToken': 'a', 'refreshToken': 'r'}},
        (a, rt) async => saved = '$a/$rt',
      );
      expect(r, RefreshOutcome.ok);
      expect(saved, 'a/r');
    });
    test('2xx with non-success code or missing tokens -> invalid', () async {
      expect(await classifyRefreshSuccess({'code': 'token_invalid'}, noSave),
          RefreshOutcome.invalid);
      expect(
          await classifyRefreshSuccess(
              {'code': 'success', 'result': {'accessToken': 'a'}}, noSave),
          RefreshOutcome.invalid);
    });
    test('non-JSON body -> network', () async {
      expect(await classifyRefreshSuccess('<html>', noSave), RefreshOutcome.network);
    });
  });

  group('AuthInterceptor end-to-end (mock adapter)', () {
    late TokenStorage storage;

    setUp(() async {
      FlutterSecureStorage.setMockInitialValues({
        'snaf_access_token': 'old-access',
        'snaf_refresh_token': 'old-refresh',
      });
      storage = TokenStorage();
    });

    ApiClient make(Future<ResponseBody> Function(RequestOptions o) h) =>
        ApiClient(
          baseUrl: 'http://test.local',
          tokenStorage: storage,
          httpClientAdapter: _FakeAdapter(h),
        );

    Future<DioException> getAndFail(ApiClient c) async {
      try {
        await c.dio.get('/profile');
      } on DioException catch (e) {
        return e;
      }
      fail('expected DioException');
    }

    test('refresh network error keeps tokens, no force-logout', () async {
      var logouts = 0;
      final c = make((o) async {
        if (o.path == '/auth/refresh') {
          throw DioException(
              requestOptions: o, type: DioExceptionType.connectionError);
        }
        return _json(401, {'code': 'unauthorized'});
      });
      c.onForceLogout.listen((_) => logouts++);
      final e = await getAndFail(c);
      await Future<void>.delayed(Duration.zero);
      expect(e.response?.statusCode, 401); // original error
      expect(await storage.readRefreshToken(), 'old-refresh');
      expect(await storage.readAccessToken(), 'old-access');
      expect(logouts, 0);
    });

    test('refresh 503 maintenance keeps tokens and emits maintenance', () async {
      var maint = 0;
      final c = make((o) async {
        if (o.path == '/auth/refresh') {
          return _json(503, {'code': 'maintenance', 'message': 'x'});
        }
        return _json(401, {'code': 'unauthorized'});
      });
      c.onMaintenance.listen((_) => maint++);
      await getAndFail(c);
      await Future<void>.delayed(Duration.zero);
      expect(await storage.readRefreshToken(), 'old-refresh');
      expect(maint, 1);
    });

    test('refresh 401 clears tokens and force-logs-out', () async {
      var logouts = 0;
      final c = make((o) async {
        if (o.path == '/auth/refresh') return _json(401, {'code': 'token_invalid'});
        return _json(401, {'code': 'unauthorized'});
      });
      c.onForceLogout.listen((_) => logouts++);
      await getAndFail(c);
      await Future<void>.delayed(Duration.zero);
      expect(await storage.readRefreshToken(), isNull);
      expect(logouts, 1);
    });

    test('refresh ok retries; retry failure does not log out', () async {
      var logouts = 0;
      final c = make((o) async {
        if (o.path == '/auth/refresh') {
          return _json(200, {
            'code': 'success',
            'result': {'accessToken': 'new-a', 'refreshToken': 'new-r'},
          });
        }
        return _json(o.headers['Authorization'] == 'Bearer new-a' ? 500 : 401,
            {'code': 'boom'});
      });
      c.onForceLogout.listen((_) => logouts++);
      final e = await getAndFail(c);
      await Future<void>.delayed(Duration.zero);
      expect(e.response?.statusCode, 500);
      expect(await storage.readRefreshToken(), 'new-r');
      expect(logouts, 0);
    });

    test('503 maintenance is throttled to one event per window', () async {
      var maint = 0;
      final c = make((o) async => _json(503, {'code': 'maintenance'}));
      c.onMaintenance.listen((_) => maint++);
      for (var i = 0; i < 3; i++) {
        await getAndFail(c);
      }
      await Future<void>.delayed(Duration.zero);
      expect(maint, 1);
    });

    test('plain 503 without maintenance code does not emit', () async {
      var maint = 0;
      final c = make((o) async => _json(503, {'code': 'other'}));
      c.onMaintenance.listen((_) => maint++);
      await getAndFail(c);
      await Future<void>.delayed(Duration.zero);
      expect(maint, 0);
    });
  });

  group('maintenance helpers', () {
    test('recheck delay stays within 25..35 s and varies', () {
      final rnd = Random(42);
      final values = {
        for (var i = 0; i < 200; i++) maintenanceRecheckDelay(rnd).inMilliseconds
      };
      expect(values.every((v) => v >= 25000 && v <= 35000), isTrue);
      expect(values.length, greaterThan(10));
    });

    test('EventThrottle allows once per interval', () {
      var t = DateTime(2026, 1, 1);
      final th = EventThrottle(const Duration(seconds: 10), now: () => t);
      expect(th.tryAcquire(), isTrue);
      t = t.add(const Duration(seconds: 9));
      expect(th.tryAcquire(), isFalse);
      t = t.add(const Duration(seconds: 1));
      expect(th.tryAcquire(), isTrue);
    });
  });
}

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/data/models/api_response.dart';

void main() {
  final req = RequestOptions(path: '/x');

  test('cancel -> request_cancelled, tiếng Việt', () {
    final e = ApiException.fromDioException(DioException(
      requestOptions: req,
      type: DioExceptionType.cancel,
      message: 'Session changed while request was in flight.',
    ));
    expect(e.code, 'request_cancelled');
    expect(e.isCancelled, isTrue);
    expect(e.message, isNot(contains('Session')));
  });

  test('unknown không response -> message dự phòng tiếng Việt', () {
    final e = ApiException.fromDioException(DioException(
      requestOptions: req,
      type: DioExceptionType.unknown,
      message: 'Some English error',
    ));
    expect(e.code, 'unknown_error');
    expect(e.isCancelled, isFalse);
    expect(e.message, 'Có lỗi xảy ra, vui lòng thử lại.');
  });
}

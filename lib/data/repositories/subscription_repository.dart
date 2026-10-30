import 'package:dio/dio.dart';

import '../api_client.dart';
import '../models/api_response.dart';
import '../models/billing.dart';
import '../models/entitlements.dart';

/// Gói Free/Pro + thanh toán.
///
/// Entitlements đã có ở backend. Thanh toán CHƯA có backend — các
/// endpoint `/billing/*` dưới đây là contract dự kiến; khi backend chưa có,
/// lỗi 404 được đổi thành `billing_unavailable` để UI báo "sắp ra mắt".
abstract interface class SubscriptionRepository {
  /// GET /me/entitlements
  Future<Entitlements> getEntitlements();

  /// GET /billing/plans — giá gói theo user (có thể đang giảm lần nạp đầu).
  Future<PlanPricing> getPlans();

  /// POST /billing/checkout {cycle, method} — tạo đơn thanh toán.
  Future<CheckoutSession> createCheckout(BillingCycle cycle, PaymentMethod method);

  /// GET /billing/checkout/{id} — trạng thái đơn (app poll trong lúc chờ).
  Future<CheckoutStatus> getCheckoutStatus(String id);

  /// DELETE /billing/checkout/{id} — huỷ đơn đang chờ.
  Future<CheckoutStatus> cancelCheckout(String id);
}

const billingUnavailable = ApiException(
  code: 'billing_unavailable',
  message: 'Thanh toán online sắp ra mắt, bạn vui lòng quay lại sau nhé.',
);

class DioSubscriptionRepository implements SubscriptionRepository {
  DioSubscriptionRepository(this._apiClient);

  final ApiClient _apiClient;

  Dio get _dio => _apiClient.dio;

  Future<T> _call<T>(Future<Response<dynamic>> Function() request,
      T Function(Object? json) parse) async {
    try {
      final resp = await request();
      final apiResponse =
          ApiResponse.fromJson(resp.data as Map<String, dynamic>, parse);
      return apiResponse.result as T;
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<T> _billing<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on ApiException catch (e) {
      if (e.code == 'api_not_found' || e.code == 'resource_not_found') {
        throw billingUnavailable;
      }
      rethrow;
    }
  }

  static Entitlements _entitlements(Object? json) =>
      Entitlements.fromJson(json as Map<String, dynamic>);

  @override
  Future<Entitlements> getEntitlements() =>
      _call(() => _dio.get('/me/entitlements'), _entitlements);

  @override
  Future<PlanPricing> getPlans() => _call(
        () => _dio.get('/billing/plans'),
        (json) => PlanPricing.fromJson(json as Map<String, dynamic>),
      );

  @override
  Future<CheckoutSession> createCheckout(BillingCycle cycle, PaymentMethod method) =>
      _billing(() => _call(
            () => _dio.post('/billing/checkout', data: {
              'cycle': cycle.apiValue,
              'method': method.apiValue,
            }),
            (json) => CheckoutSession.fromJson(json as Map<String, dynamic>),
          ));

  @override
  Future<CheckoutStatus> getCheckoutStatus(String id) => _billing(() => _call(
        () => _dio.get('/billing/checkout/$id'),
        (json) => CheckoutStatus.fromApi(
            (json as Map<String, dynamic>)['status'] as String?),
      ));

  @override
  Future<CheckoutStatus> cancelCheckout(String id) => _billing(() => _call(
        () => _dio.delete('/billing/checkout/$id'),
        (json) => CheckoutStatus.fromApi(
            (json as Map<String, dynamic>)['status'] as String?),
      ));
}

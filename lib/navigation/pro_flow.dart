import 'package:go_router/go_router.dart';

import '../data/models/billing.dart';
import '../screens/pro/checkout_screen.dart';
import '../screens/pro/payment_screen.dart';
import '../screens/pro/payment_success_screen.dart';
import '../screens/pro/pro_screen.dart';
import 'navigation_types.dart';

final proRoutes = <RouteBase>[
  GoRoute(
    path: AppRoutes.pro,
    builder: (_, __) => const ProScreen(),
  ),
  GoRoute(
    path: AppRoutes.proCheckout,
    builder: (_, state) {
      final raw = state.uri.queryParameters['cycle'];
      final cycle = BillingCycle.values.firstWhere(
        (c) => c.apiValue == raw,
        orElse: () => BillingCycle.yearly,
      );
      return CheckoutScreen(initialCycle: cycle);
    },
  ),
  GoRoute(
    path: AppRoutes.proPayment,
    // extra mất khi reload trang web → PaymentRoute tự khôi phục từ storage,
    // không có gì để khôi phục thì quay về chọn gói.
    builder: (_, state) => PaymentRoute(extra: state.extra),
  ),
  GoRoute(
    path: AppRoutes.proSuccess,
    builder: (_, state) => PaymentSuccessScreen(cycle: state.extra as BillingCycle?),
  ),
];

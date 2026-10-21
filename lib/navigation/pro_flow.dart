import 'package:go_router/go_router.dart';

import '../data/models/billing.dart';
import '../screens/pro/checkout_screen.dart';
import '../screens/pro/payment_screen.dart';
import '../screens/pro/payment_success_screen.dart';
import '../screens/pro/pro_screen.dart';
import 'navigation_types.dart';
import 'page_transitions.dart';

final proRoutes = <RouteBase>[
  GoRoute(
    path: AppRoutes.pro,
    pageBuilder: (_, state) => fadeThroughPage(state: state, child: const ProScreen()),
  ),
  GoRoute(
    path: AppRoutes.proCheckout,
    pageBuilder: (_, state) {
      final raw = state.uri.queryParameters['cycle'];
      final cycle = BillingCycle.values.firstWhere(
        (c) => c.apiValue == raw,
        orElse: () => BillingCycle.yearly,
      );
      return fadeThroughPage(state: state, child: CheckoutScreen(initialCycle: cycle));
    },
  ),
  GoRoute(
    path: AppRoutes.proPayment,
    // extra có thể mất (vd. app bị kill) → PaymentRoute tự khôi phục từ storage,
    // không có gì để khôi phục thì quay về chọn gói.
    pageBuilder: (_, state) =>
        fadeThroughPage(state: state, child: PaymentRoute(extra: state.extra)),
  ),
  GoRoute(
    path: AppRoutes.proSuccess,
    pageBuilder: (_, state) => fadeThroughPage(
      state: state,
      child: PaymentSuccessScreen(cycle: state.extra as BillingCycle?),
    ),
  ),
];

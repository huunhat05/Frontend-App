import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/billing.dart';
import '../../data/models/api_response.dart';
import '../../data/pending_checkout_store.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../providers/demo_provider.dart';
import '../../providers/payment_flow_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/app_status/neu_dialog_shell.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/neu/neu.dart';
import '../../widgets/payment/payment_cards.dart';
import '../../widgets/payment/payment_side_panel.dart';
import '../../widgets/pro/pro_badge.dart';
import 'checkout_screen.dart' show PaymentMethodLogo;
import 'pro_widgets.dart';
import 'qr_image_export.dart';

/// Route wrapper: lấy session từ `extra`, hoặc khôi phục từ storage khi
/// `extra` bị mất (vd. app bị kill). Không có gì để khôi phục → về chọn gói.
class PaymentRoute extends ConsumerStatefulWidget {
  final Object? extra;

  const PaymentRoute({super.key, this.extra});

  @override
  ConsumerState<PaymentRoute> createState() => _PaymentRouteState();
}

class _PaymentRouteState extends ConsumerState<PaymentRoute> {
  CheckoutSession? _session;
  bool _redirected = false;
  bool _restoreFailed = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final storage = ref.read(tokenStorageProvider);
    final generation = storage.sessionGeneration;
    bool current() => mounted && storage.isCurrentSession(generation);
    if (_restoreFailed) setState(() => _restoreFailed = false);
    try {
      final owner = await storage.readAccountId();
      if (!current()) return;
      final extra = widget.extra;
      final stored = owner == null ? null : extra is CheckoutSession
          ? extra : await PendingCheckoutStore.load(accountId: owner);
      if (!current()) return;
      if (stored != null) {
        // Also validates legacy records that have no account identifier. Never
        // display saved transfer instructions before ownership is confirmed.
        final status = await ref.read(subscriptionRepositoryProvider)
            .getCheckoutStatus(stored.id);
        if (!current()) return;
        if (status == CheckoutStatus.pending) {
          await PendingCheckoutStore.save(stored, accountId: owner,
              isCurrentSession: current);
          if (current()) setState(() => _session = stored);
          return;
        }
        await PendingCheckoutStore.clear(stored.id);
        if (!mounted || !current()) return;
        if (status == CheckoutStatus.paid) {
          ref.invalidate(entitlementsProvider);
          context.go(AppRoutes.proSuccess, extra: stored.cycle);
          return;
        }
      }
      if (_redirected || !mounted) return;
      _redirected = true;
      context.go(AppRoutes.pro);
    } on ApiException catch (e) {
      if (!mounted || !current()) return;
      if (e.code == 'checkout_not_found') {
        context.go(AppRoutes.pro);
      } else {
        setState(() => _restoreFailed = true);
      }
    } catch (_) {
      if (current()) setState(() => _restoreFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_restoreFailed) {
      return Scaffold(body: SafeArea(child: Center(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Không kiểm tra được giao dịch. Vui lòng thử lại.'),
          TextButton(onPressed: _restore, child: const Text('Thử lại')),
        ],
      ))));
    }
    final s = _session;
    if (s == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // key theo id: đổi đơn thì dựng lại state (timer, trạng thái).
    return PaymentScreen(key: ValueKey(s.id), session: s);
  }
}

/// Bước 2b: chờ thanh toán.
///
/// - Chuyển khoản QR: hiện VietQR + thông tin chuyển khoản (sao chép được),
///   đếm ngược hạn mã, tự kiểm tra trạng thái mỗi 3 giây.
/// - Cổng khác (MoMo/VNPay, chưa mở cho người dùng): nút mở trang của cổng.
class PaymentScreen extends ConsumerStatefulWidget {
  final CheckoutSession session;

  /// Đồng hồ máy — chỉ để test (DateTime.now() không bị fake trong widget test).
  @visibleForTesting
  final DateTime Function()? now;

  const PaymentScreen({super.key, required this.session, this.now});

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  late final AppLifecycleListener _lifecycle;
  bool _cancelDialogOpen = false;
  bool _savingQr = false;
  BuildContext? _dialogCtx;

  CheckoutSession get _s => widget.session;

  PaymentFlowArgs get _args => PaymentFlowArgs(_s, now: widget.now);

  @override
  void initState() {
    super.initState();
    // Quay lại từ app ngân hàng → hỏi ngay.
    _lifecycle = AppLifecycleListener(onResume: () {
      if (!mounted) return;
      ref.read(paymentFlowProvider(_args).notifier).onResume();
    });
  }

  /// Đóng dialog xác nhận huỷ (nếu đang mở) để không đè lên màn kế tiếp.
  void _closeCancelDialog() {
    final ctx = _dialogCtx;
    if (ctx != null && ctx.mounted) Navigator.of(ctx).pop(false);
    _dialogCtx = null;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Rời màn: có màn trước thì pop, không (vd khôi phục từ storage) thì về chọn gói.
  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('${AppRoutes.proCheckout}?cycle=${_s.cycle.apiValue}');
    }
  }

  void _onFlowChanged(PaymentFlowState? prev, PaymentFlowState next) {
    if ((next.ended || next.paid) && !(prev?.ended ?? false) && !(prev?.paid ?? false)) {
      _closeCancelDialog();
    }
    if (next.event == null || next.eventSeq == prev?.eventSeq) return;
    switch (next.event!) {
      case PaymentFlowEvent.paid:
        context.go(AppRoutes.proSuccess, extra: _s.cycle);
      case PaymentFlowEvent.leave:
        _leave();
      case PaymentFlowEvent.stillPending:
        AppToast.info(context, 'Chưa nhận được thanh toán. Nếu đã chuyển, vui lòng đợi thêm ít phút.');
      case PaymentFlowEvent.checkFailed:
        AppToast.error(context, 'Không kiểm tra được, vui lòng thử lại.');
      case PaymentFlowEvent.cancelFailed:
        AppToast.error(context, 'Không huỷ được giao dịch, vui lòng thử lại.');
    }
  }

  Future<void> _cancel() async {
    final flow = ref.read(paymentFlowProvider(_args).notifier);
    if (!flow.canCancel || _cancelDialogOpen) return;
    _cancelDialogOpen = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        _dialogCtx = ctx;
        return NeuDialogShell(
        icon: Icons.close_rounded,
        iconTone: NeuTones.warningSoft,
        iconColor: const Color(0xFF92650A),
        title: 'Huỷ giao dịch?',
        message: 'Nếu bạn ĐÃ chuyển khoản, đừng huỷ — Snaf sẽ tự kích hoạt Pro khi nhận được tiền.',
        actions: [
          NeuButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            tone: NeuTones.secondaryButton,
            height: 48,
            child: Text('Huỷ giao dịch', style: NeuText.button16Ink),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
            child: Text('Tiếp tục thanh toán', style: GoogleFonts.inter(color: ProColors.violet)),
          ),
        ],
        );
      },
    );
    _dialogCtx = null;
    _cancelDialogOpen = false;
    if (ok != true || !mounted) return;
    await flow.cancel();
  }

  Future<void> _copy(String label, String value, {bool digitsOnly = false, bool stripSpaces = false}) async {
    var text = value;
    if (digitsOnly) {
      text = value.replaceAll(RegExp(r'\D'), '');
    } else if (stripSpaces) {
      text = value.replaceAll(' ', '');
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) AppToast.success(context, 'Đã sao chép $label');
  }

  /// Lưu ảnh QR + thông tin chuyển khoản vào thư viện ảnh (album "Snaf") để
  /// chọn trong app ngân hàng → Quét QR → chọn ảnh.
  Future<void> _saveQr() async {
    if (_savingQr) return;
    setState(() => _savingQr = true);
    try {
      if (!await Gal.hasAccess(toAlbum: true) && !await Gal.requestAccess(toAlbum: true)) {
        if (mounted) AppToast.error(context, 'Cần cấp quyền lưu ảnh để tải mã QR.');
        return;
      }
      final bytes = await QrImageExport.render(_s);
      await Gal.putImageBytes(bytes, album: 'Snaf', name: 'snaf-qr-${_s.id}');
      HapticFeedback.lightImpact();
      if (mounted) AppToast.success(context, 'Đã lưu mã QR vào thư viện ảnh');
    } on GalException catch (e) {
      if (!mounted) return;
      AppToast.error(
          context,
          switch (e.type) {
            GalExceptionType.accessDenied => 'Cần cấp quyền lưu ảnh để tải mã QR.',
            GalExceptionType.notEnoughSpace => 'Máy không đủ dung lượng để lưu ảnh.',
            _ => 'Không lưu được mã QR, vui lòng chụp màn hình.',
          });
    } catch (_) {
      if (mounted) AppToast.error(context, 'Không lưu được mã QR, vui lòng chụp màn hình.');
    } finally {
      if (mounted) setState(() => _savingQr = false);
    }
  }

  Future<void> _openGateway() async {
    final url = _s.redirectUrl;
    if (url == null) return;
    final ok = await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
    if (!ok && mounted) AppToast.error(context, 'Không mở được trang thanh toán.');
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(paymentFlowProvider(_args));
    ref.listen(paymentFlowProvider(_args), _onFlowChanged);
    final ended = flow.ended;
    return PopScope(
      canPop: ended,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: ProScaffold(
        title: 'Thanh toán',
        onBack: ended ? null : _cancel,
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const CheckoutSteps(current: 1),
                  const SizedBox(height: 20),
                  ended ? EndedCard(status: flow.status, onRetry: _leave) : _mainCard(flow),
                  const SizedBox(height: 20),
                  SidePanel(
                    session: _s,
                    ended: ended,
                    checking: flow.checking,
                    onCheck: () => ref.read(paymentFlowProvider(_args).notifier).checkStatus(manual: true),
                    onCancel: _cancel,
                    onCopy: _copy,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mainCard(PaymentFlowState flow) {
    final mm = flow.left.inMinutes.remainder(60).toString().padLeft(2, '0');
    final ss = flow.left.inSeconds.remainder(60).toString().padLeft(2, '0');
    final status = WaitingPill(
        text: flow.overdue ? 'Đang kiểm tra...' : 'Đang chờ thanh toán · $mm:$ss');

    if (!_s.method.showsQr) {
      return NeuCard(
        radius: 28,
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            PaymentMethodLogo(method: _s.method, size: 64),
            const SizedBox(height: 16),
            Text('Thanh toán qua ${_s.method.title}',
                style: GoogleFonts.baloo2(fontSize: 20, fontWeight: FontWeight.w700, color: ProColors.ink)),
            const SizedBox(height: 6),
            Text(formatVnd(_s.amount),
                style: GoogleFonts.baloo2(fontSize: 30, fontWeight: FontWeight.w800, color: ProColors.violet)),
            const SizedBox(height: 14),
            status,
            const SizedBox(height: 20),
            NeuButton(
              onPressed: _openGateway,
              tone: NeuTones.violet,
              height: 52,
              child: Text('Mở ${_s.method.title} để thanh toán',
                  style: NeuText.button16Ink.copyWith(color: NeuTones.violet.onColor)),
            ),
            const SizedBox(height: 12),
            Text('Thanh toán xong, quay lại trang này — Pro sẽ được kích hoạt tự động.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 12.5, height: 1.45, color: ProColors.muted)),
          ],
        ),
      );
    }

    return NeuCard(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Column(
        children: [
          if (ref.watch(demoSessionProvider)) ...[
            const DemoBanner(),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              Text('Quét mã để thanh toán',
                  style: GoogleFonts.baloo2(fontSize: 18, fontWeight: FontWeight.w700, color: ProColors.ink)),
              const Spacer(),
              const ProBadge(fontSize: 10),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE4D6FA), width: 1.5),
            ),
            child: Semantics(
              label: 'Mã QR chuyển khoản ${formatVnd(_s.amount)}',
              child: QrView(
                session: _s,
                size: 220,
                onRetry: _leave,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(formatVnd(_s.amount),
              style: GoogleFonts.baloo2(fontSize: 30, fontWeight: FontWeight.w800, color: ProColors.ink, height: 1)),
          const SizedBox(height: 4),
          Text('Snaf Pro · ${_s.cycle.label}', style: GoogleFonts.inter(fontSize: 12.5, color: ProColors.muted)),
          if (_s.originalAmount > _s.amount) ...[
            const SizedBox(height: 10),
            DiscountPill(session: _s),
          ],
          const SizedBox(height: 14),
          status,
          if (QrImageExport.canExport(_s)) ...[
            const SizedBox(height: 16),
            NeuButton(
              onPressed: _savingQr ? null : _saveQr,
              loading: _savingQr,
              tone: NeuTones.secondaryButton,
              height: 48,
              semanticLabel: 'Tải mã QR về máy',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.download_rounded, size: 20, color: ProColors.violet),
                  const SizedBox(width: 8),
                  Text('Tải mã QR về máy', style: NeuText.button16Ink),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

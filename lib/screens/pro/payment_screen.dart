import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/billing.dart';
import '../../data/models/api_response.dart';
import '../../data/pending_checkout_store.dart';
import '../../navigation/navigation_types.dart';
import '../../providers/auth_provider.dart';
import '../../providers/demo_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../widgets/app_status/neu_dialog_shell.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/neu/neu.dart';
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
  /// Quá hạn theo đồng hồ máy vẫn tiếp tục hỏi server (nguồn sự thật) trong
  /// khoảng này; hết khoảng mà server vẫn chưa nói gì mới tự coi là hết hạn.
  static const _overdueGrace = Duration(minutes: 2);

  late final AppLifecycleListener _lifecycle;
  bool _overdue = false;
  Timer? _poll;
  Timer? _tick;
  Duration _left = Duration.zero;
  CheckoutStatus _status = CheckoutStatus.pending;
  bool _checking = false;
  bool _paid = false;
  bool _cancelling = false;
  bool _cancelDialogOpen = false;
  bool _savingQr = false;
  BuildContext? _dialogCtx;
  late final int _sessionGeneration;

  bool get _currentSession => mounted && ref.read(tokenStorageProvider)
      .isCurrentSession(_sessionGeneration);

  CheckoutSession get _s => widget.session;

  @override
  void initState() {
    super.initState();
    _sessionGeneration = ref.read(tokenStorageProvider).sessionGeneration;
    // Quay lại từ app ngân hàng → hỏi ngay.
    _lifecycle = AppLifecycleListener(onResume: () {
      if (!mounted) return;
      _updateLeft();
      _checkStatus();
    });
    _persist();
    _updateLeft();
    _startTimers();
    // Vừa khôi phục: biết ngay đơn còn sống hay đã xong.
    _checkStatus();
  }

  Future<void> _persist() async {
    final storage = ref.read(tokenStorageProvider);
    final account = await storage.readAccountId();
    if (!_currentSession || account == null) return;
    await PendingCheckoutStore.save(_s, accountId: account,
        isCurrentSession: () => _currentSession);
  }

  void _startTimers() {
    _stopTimers();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _updateLeft());
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _checkStatus());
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
    _poll?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  void _updateLeft() {
    if (_paid || _status != CheckoutStatus.pending) return;
    final left = _s.localDeadline.difference(widget.now?.call() ?? DateTime.now());
    final overdue = left <= Duration.zero;
    setState(() {
      _left = overdue ? Duration.zero : left;
      _overdue = overdue;
    });
    // Không dừng poll chỉ vì đếm ngược về 0 (đồng hồ máy có thể lệch): chờ
    // server báo expired, quá grace mà vẫn im lặng mới tự coi là hết hạn.
    if (overdue && left.abs() > _overdueGrace) {
      _stopTimers();
      _closeCancelDialog();
      PendingCheckoutStore.clear(_s.id);
      setState(() => _status = CheckoutStatus.expired);
    }
  }

  /// Rời màn: có màn trước thì pop, không (vd khôi phục từ storage) thì về chọn gói.
  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('${AppRoutes.proCheckout}?cycle=${_s.cycle.apiValue}');
    }
  }

  void _stopTimers() {
    _poll?.cancel();
    _tick?.cancel();
  }

  Future<void> _checkStatus({bool manual = false}) async {
    if (!_currentSession || _checking || _cancelling || _paid || _status != CheckoutStatus.pending) return;
    _checking = true;
    if (manual) setState(() {});
    try {
      final status = await ref.read(subscriptionRepositoryProvider).getCheckoutStatus(_s.id);
      if (!mounted || !_currentSession) return;
      if (status == CheckoutStatus.paid) {
        _paid = true;
        _stopTimers();
        PendingCheckoutStore.clear(_s.id);
        _closeCancelDialog();
        ref.invalidate(entitlementsProvider);
        if (mounted && _currentSession) context.go(AppRoutes.proSuccess, extra: _s.cycle);
        return;
      }
      if (status != CheckoutStatus.pending) {
        _stopTimers();
        _closeCancelDialog();
        PendingCheckoutStore.clear(_s.id);
        setState(() => _status = status);
      } else if (manual) {
        AppToast.info(context, 'Chưa nhận được thanh toán. Nếu đã chuyển, vui lòng đợi thêm ít phút.');
      }
    } catch (_) {
      if (manual && mounted) AppToast.error(context, 'Không kiểm tra được, vui lòng thử lại.');
    } finally {
      _checking = false;
      if (manual && mounted) setState(() {});
    }
  }

  Future<void> _cancel() async {
    if (!_currentSession || _cancelling || _cancelDialogOpen || _paid) return;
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
    // Đã thanh toán (hoặc đang chuyển sang màn thành công) trong lúc mở dialog -> không huỷ.
    if (ok != true || !_currentSession || _paid) return;
    _cancelling = true;
    _stopTimers();
    try {
      final status = await ref.read(subscriptionRepositoryProvider).cancelCheckout(_s.id);
      if (!_currentSession) return;
      if (status == CheckoutStatus.pending) {
        throw StateError('Checkout is still pending');
      }
      await PendingCheckoutStore.clear(_s.id);
      if (!mounted || !_currentSession) return;
      if (status == CheckoutStatus.paid) {
        _paid = true;
        ref.invalidate(entitlementsProvider);
        context.go(AppRoutes.proSuccess, extra: _s.cycle);
      } else if (!_paid) {
        _leave();
      }
    } catch (_) {
      if (!mounted) return;
      AppToast.error(context, 'Không huỷ được giao dịch, vui lòng thử lại.');
      // Giữ người dùng ở lại màn hình: bật lại đếm ngược + kiểm tra trạng thái.
      if (_status == CheckoutStatus.pending && !_paid) _startTimers();
    } finally {
      _cancelling = false;
      if (mounted) setState(() {});
    }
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
    final ended = _status != CheckoutStatus.pending;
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
                  ended ? _EndedCard(status: _status, onRetry: _leave) : _mainCard(),
                  const SizedBox(height: 20),
                  _SidePanel(
                    session: _s,
                    ended: ended,
                    checking: _checking,
                    onCheck: () => _checkStatus(manual: true),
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

  Widget _mainCard() {
    final mm = _left.inMinutes.remainder(60).toString().padLeft(2, '0');
    final ss = _left.inSeconds.remainder(60).toString().padLeft(2, '0');
    final status = _WaitingPill(
        text: _overdue ? 'Đang kiểm tra...' : 'Đang chờ thanh toán · $mm:$ss');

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
            const _DemoBanner(),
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
              child: _QrView(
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
            _DiscountPill(session: _s),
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

/// Chế độ demo: tài khoản/QR là giả, không được chuyển tiền thật.
class _DemoBanner extends StatelessWidget {
  const _DemoBanner();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFFFE9E9),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5484D)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFE5484D), borderRadius: BorderRadius.circular(8)),
              child: Text('DEMO',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Mã giả lập — KHÔNG chuyển tiền thật. Đơn sẽ tự xác nhận sau vài giây.',
                  style: GoogleFonts.inter(fontSize: 12, height: 1.35, fontWeight: FontWeight.w600, color: const Color(0xFF9B1C1F))),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mã QR thật: ưu tiên chuỗi VietQR [CheckoutSession.qrPayload]; không có thì
/// ảnh [CheckoutSession.qrImageUrl]; không có cả hai thì báo lỗi (không bao giờ
/// vẽ QR giả từ id đơn).
class _QrView extends StatelessWidget {
  final CheckoutSession session;
  final double size;
  final VoidCallback onRetry;

  const _QrView({required this.session, required this.size, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final payload = session.qrPayload;
    final url = session.qrImageUrl;
    if (payload != null && payload.trim().isNotEmpty) {
      return QrImageView(
        data: payload,
        size: size,
        padding: EdgeInsets.zero,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: ProColors.ink),
        dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square, color: ProColors.ink),
        errorStateBuilder: (_, __) => _error(),
      );
    }
    if (url != null && url.trim().isNotEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          loadingBuilder: (_, child, progress) => progress == null
              ? child
              : const Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          errorBuilder: (_, __, ___) => _error(),
        ),
      );
    }
    return _error();
  }

  Widget _error() => SizedBox(
        width: size,
        height: size,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.qr_code_2_rounded, size: 40, color: ProColors.muted),
            const SizedBox(height: 10),
            Text('Không tải được mã QR',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: ProColors.ink)),
            const SizedBox(height: 10),
            TextButton(
              onPressed: onRetry,
              child: Text('Tạo mã mới', style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: ProColors.violet)),
            ),
          ],
        ),
      );
}

/// Nhãn ưu đãi dưới số tiền: giá gốc gạch ngang + % giảm + số tiền tiết kiệm.
class _DiscountPill extends StatelessWidget {
  final CheckoutSession session;
  const _DiscountPill({required this.session});

  static const _fg = Color(0xFF0A6B4B);

  @override
  Widget build(BuildContext context) {
    final s = session;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: const Color(0xFFDCF0E7), borderRadius: BorderRadius.circular(12)),
      child: Text.rich(
        TextSpan(children: [
          const WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsets.only(right: 6),
              child: Icon(Icons.local_offer_rounded, size: 16, color: _fg),
            ),
          ),
          TextSpan(
            text: 'Đã giảm ${s.discountPercent}% lần nạp đầu',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const TextSpan(text: ' · '),
          TextSpan(
            text: formatVnd(s.originalAmount),
            style: const TextStyle(decoration: TextDecoration.lineThrough, decorationColor: _fg),
          ),
          TextSpan(text: ' · tiết kiệm ${formatVnd(s.originalAmount - s.amount)}'),
        ]),
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(fontSize: 13, color: _fg, height: 1.4),
      ),
    );
  }
}

class _WaitingPill extends StatefulWidget {
  final String text;
  const _WaitingPill({required this.text});

  @override
  State<_WaitingPill> createState() => _WaitingPillState();
}

class _WaitingPillState extends State<_WaitingPill> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: const Color(0xFFFFF6E5), borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: Tween(begin: .3, end: 1.0).animate(_c),
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(color: ProColors.amber, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 8),
            Text(widget.text,
                style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF92650A),
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ],
        ),
      ),
    );
  }
}

class _SidePanel extends StatelessWidget {
  final CheckoutSession session;
  final bool ended;
  final bool checking;
  final VoidCallback onCheck;
  final VoidCallback onCancel;
  final void Function(String label, String value, {bool digitsOnly, bool stripSpaces}) onCopy;

  const _SidePanel({
    required this.session,
    required this.ended,
    required this.checking,
    required this.onCheck,
    required this.onCancel,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final qr = session.method.showsQr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (qr && !ended) ...[
          const ProSectionTitle('Thông tin chuyển khoản'),
          NeuCard(
            radius: 22,
            depth: 5,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                _InfoRow(label: 'Ngân hàng', value: session.bankName ?? '—'),
                _InfoRow(
                  label: 'Số tài khoản',
                  value: session.accountNumber ?? '—',
                  onCopy: session.accountNumber == null
                      ? null
                      : () => onCopy('số tài khoản', session.accountNumber!, digitsOnly: true),
                ),
                _InfoRow(label: 'Chủ tài khoản', value: session.accountName ?? '—'),
                _InfoRow(
                  label: 'Số tiền',
                  value: formatVnd(session.amount),
                  onCopy: () => onCopy('số tiền', session.amount.toString(), digitsOnly: true),
                ),
                _InfoRow(
                  label: 'Nội dung',
                  value: session.transferNote ?? '—',
                  highlight: true,
                  onCopy: session.transferNote == null
                      ? null
                      : () => onCopy('nội dung chuyển khoản', session.transferNote!),
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const ProNote(
            icon: Icons.error_outline_rounded,
            text: 'Giữ nguyên nội dung chuyển khoản để được xác nhận tự động.',
          ),
          const SizedBox(height: 20),
          const ProSectionTitle('Cách thanh toán'),
          // Trên điện thoại không tự quét được màn hình của chính mình.
          const _Steps(steps: [
            'Bấm "Tải mã QR về máy" (hoặc chụp màn hình), hoặc sao chép số tài khoản ở trên',
            'Mở app ngân hàng → Quét QR → chọn ảnh mã QR vừa lưu',
            'Kiểm tra số tiền, nội dung rồi xác nhận',
          ]),
        ],
        if (!ended) ...[
          const SizedBox(height: 20),
          NeuButton(
            onPressed: checking ? null : onCheck,
            loading: checking,
            tone: NeuTones.secondaryButton,
            height: 50,
            child: Text('Tôi đã thanh toán', style: NeuText.button16Ink),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: onCancel,
            child: Text('Huỷ giao dịch', style: GoogleFonts.inter(color: ProColors.muted)),
          ),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onCopy;
  final bool highlight;
  final bool last;

  const _InfoRow({
    required this.label,
    required this.value,
    this.onCopy,
    this.highlight = false,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFEDE8F4))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: GoogleFonts.inter(fontSize: 12.5, color: ProColors.muted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: highlight ? ProColors.violet : ProColors.ink,
              ),
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: 'Sao chép',
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 17, color: ProColors.violet),
            )
          else
            const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  final List<String> steps;
  const _Steps({required this.steps});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: ProColors.softBg, shape: BoxShape.circle),
                  child: Text('${i + 1}',
                      style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700, color: ProColors.violet)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(steps[i],
                        style: GoogleFonts.inter(fontSize: 13.5, height: 1.4, color: ProColors.ink)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _EndedCard extends StatelessWidget {
  final CheckoutStatus status;
  final VoidCallback onRetry;
  const _EndedCard({required this.status, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final expired = status == CheckoutStatus.expired;
    return NeuCard(
      radius: 28,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          NeuSurface(
            tone: NeuTones.warningSoft,
            radius: 20,
            depth: NeuDepth.m,
            flat: true,
            width: 64,
            height: 64,
            child: Icon(expired ? Icons.timer_off_rounded : Icons.cancel_outlined,
                size: 30, color: const Color(0xFF92650A)),
          ),
          const SizedBox(height: 16),
          Text(expired ? 'Mã thanh toán đã hết hạn' : 'Giao dịch đã bị huỷ',
              style: GoogleFonts.baloo2(fontSize: 20, fontWeight: FontWeight.w700, color: ProColors.ink)),
          const SizedBox(height: 6),
          Text(
            'Nếu bạn đã chuyển khoản, Pro vẫn sẽ được kích hoạt khi hệ thống nhận được tiền. Nếu chưa, hãy tạo mã mới.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 13, height: 1.5, color: ProColors.muted),
          ),
          const SizedBox(height: 20),
          NeuButton(
            onPressed: onRetry,
            tone: NeuTones.violet,
            height: 50,
            child: Text('Tạo mã mới', style: NeuText.button16Ink.copyWith(color: NeuTones.violet.onColor)),
          ),
        ],
      ),
    );
  }
}

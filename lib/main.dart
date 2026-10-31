import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/models/app_status.dart';
import 'navigation/app_router.dart';
import 'providers/app_status_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/home_provider.dart';
import 'providers/nutrition_provider.dart';
import 'theme/app_theme.dart';
import 'utils/app_logger.dart';
import 'widgets/app_status/announcement_dialog.dart';
import 'widgets/app_status/update_dialog.dart';

// TODO: bundle font Inter, Baloo Bhai 2, Baloo 2 (Regular/Medium/SemiBold/Bold .ttf) vào
// assets/fonts/ và khai báo trong pubspec.yaml. Hiện google_fonts tải font qua mạng lần đầu dùng,
// gây jank trên máy yếu (vd realme RMX3630) và trễ con trỏ/bàn phím trong TextField.
// Sau khi bundle xong mới bỏ comment dòng `GoogleFonts.config.allowRuntimeFetching = false;` bên dưới;
// bỏ trước sẽ khiến mọi text rơi về Roboto.

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Bắt lỗi toàn cục: lỗi framework và lỗi async không được bắt ở nơi khác.
  FlutterError.onError = (details) {
    if (kDebugMode) FlutterError.presentError(details);
    AppLogger.error(details.exception, details.stack,
        context: details.library ?? 'flutter');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.error(error, stack, context: 'platform');
    return true;
  };
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Colors.white,
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  // TODO: bỏ comment dòng dưới sau khi đã bundle font .ttf (xem TODO ở đầu file).
  // GoogleFonts.config.allowRuntimeFetching = false;

  // Pre-warm 3 font family để font gần như đã có trong cache khi màn đầu tiên render.
  // Chỉ giảm chứ không loại bỏ hoàn toàn việc fallback sang Roboto ở lần cài mới.
  _prewarmFonts();

  runApp(const ProviderScope(child: SnafApp()));
}

/// Tải font nền ngay sau khi khởi động; kết quả nằm trong disk cache của google_fonts nên các lần mở sau không cần mạng.
void _prewarmFonts() {
  // Bỏ qua future: chỉ cần request HTTP được phát đi trước frame đầu tiên.
  GoogleFonts.inter();
  GoogleFonts.balooBhai2();
  GoogleFonts.baloo2();
}

class SnafApp extends ConsumerStatefulWidget {
  const SnafApp({super.key});

  @override
  ConsumerState<SnafApp> createState() => _SnafAppState();
}

class _SnafAppState extends ConsumerState<SnafApp> with WidgetsBindingObserver {
  // Tránh chồng thêm dialog update/announcement khi người dùng quay lại app lúc dialog trước vẫn đang mở.
  bool _updateDialogVisible = false;
  bool _announcementDialogVisible = false;

  // Id thông báo đã hiện trong phiên đăng nhập này (reset khi đăng xuất).
  String? _announcementSeenThisSession;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }


  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState == AppLifecycleState.resumed) {
      // Refetch /app/status mỗi lần app resume để UI phản ánh thay đổi admin đã làm khi app ở nền.
      ref.invalidate(appStatusNotifierProvider);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      if (ref.read(currentDayProvider) != today) {
        ref.read(currentDayProvider.notifier).state = today;
        ref.invalidate(nutritionMonthProvider);
      }
    }
  }


  /// Gọi mỗi khi [appStatusNotifierProvider] phát [AppStatus] mới hoặc auth state đổi.
  /// Hiện dialog qua [rootNavigatorKey] để luôn có BuildContext hợp lệ, kể cả khi gọi từ lifecycle callback.
  void _evaluateDialogs() {
    final status = ref.read(appStatusNotifierProvider).valueOrNull;
    if (status == null) return;

    // Không hiện dialog khi đang bảo trì: màn chặn chiếm toàn bộ UI, dialog chồng lên sẽ khó hiểu.
    if (status.maintenance.active) return;

    final context = rootNavigatorKey.currentContext;
    if (context == null || !context.mounted) return;

    // Update dialog ưu tiên hơn. Nếu đã hiện update thì bỏ qua announcement, sẽ xét lại ở lần resume sau.
    final update = status.update;
    if (update != null && update.hasUpdate && !_updateDialogVisible) {
      _updateDialogVisible = true;
      showDialog<void>(
        context: context,
        barrierDismissible: !update.forceUpdate,
        builder: (_) => UpdateDialog(updateInfo: update),
      ).whenComplete(() => _updateDialogVisible = false);
      return;
    }
    if (_updateDialogVisible) return;

    // Announcement — chỉ hiện sau khi đã đăng nhập.
    final isAuth = ref.read(authNotifierProvider).valueOrNull ?? false;
    final announcement = status.announcement;
    if (isAuth &&
        announcement.hasAnnouncement &&
        announcement.id != null &&
        !_announcementDialogVisible) {
      _maybeShowAnnouncement(announcement);
    }
  }

  /// Hiện thông báo mỗi lần mở app / đăng nhập (một lần cho mỗi phiên đăng
  /// nhập, không lặp lại mỗi lần quay lại app) cho tới khi người dùng chọn
  /// "Không hiển thị lại".  Lựa chọn đó lưu theo id nên thông báo mới (id
  /// khác) vẫn hiện.
  Future<void> _maybeShowAnnouncement(Announcement announcement) async {
    final id = announcement.id!;
    if (_announcementSeenThisSession == id) return;
    // Đánh dấu TRƯỚC các await để resume/refetch dồn dập không mở 2 dialog.
    _announcementSeenThisSession = id;
    _announcementDialogVisible = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final hiddenKey = 'announcement_hidden_$id';
      if (prefs.getBool(hiddenKey) ?? false) return;

      // Chờ điều hướng sau đăng nhập ổn định: dialog gắn vào trang đang ở trên
      // cùng, nếu router thay trang ngay sau đó thì dialog bị gỡ theo.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      final context = rootNavigatorKey.currentContext;
      final stillAuth = ref.read(authNotifierProvider).valueOrNull ?? false;
      if (!mounted || context == null || !context.mounted || !stillAuth) {
        _announcementSeenThisSession = null;
        return;
      }

      final dontShowAgain = await showDialog<bool>(
        context: context,
        builder: (_) => AnnouncementDialog(announcement: announcement),
      );
      if (dontShowAgain ?? false) await prefs.setBool(hiddenKey, true);
    } finally {
      _announcementDialogVisible = false;
    }
  }


  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    // Router redirect xử lý trạng thái bảo trì; dialog (update/announcement) xử lý ở đây.
    ref.listen<AsyncValue<AppStatus>>(
      appStatusNotifierProvider,
      (_, next) => next.whenData((_) => _evaluateDialogs()),
    );
    // Thông báo chỉ hiện khi đã đăng nhập → xét lại ngay khi đăng nhập xong;
    // đăng xuất thì lần đăng nhập sau hiện lại.
    ref.listen<AsyncValue<bool>>(authNotifierProvider, (_, next) {
      final isAuth = next.valueOrNull;
      if (isAuth == true) {
        _evaluateDialogs();
      } else if (isAuth == false) {
        _announcementSeenThisSession = null;
      }
    });

    return MaterialApp.router(
      title: 'Snaf',
      theme: AppTheme.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _SnafScrollBehavior(),
    );
  }
}

/// Cuộn đồng bộ toàn app theo cảm giác trang Home: quán tính + nảy mép
/// (Bouncing), không có hiệu ứng stretch của Android — stretch biến dạng cả
/// trang mỗi khung hình khi chạm mép nên cuộn trông khựng. Scrollable nào tự
/// truyền `physics` (vd NeverScrollable) vẫn giữ nguyên.
class _SnafScrollBehavior extends MaterialScrollBehavior {
  const _SnafScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics();

  @override
  Widget buildOverscrollIndicator(
          BuildContext context, Widget child, ScrollableDetails details) =>
      child;
}

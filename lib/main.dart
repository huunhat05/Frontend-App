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

// ─── PERFORMANCE NOTE — Google Fonts runtime fetching ─────────────────────────
//
// By default, google_fonts downloads font files over the network on first use.
// On a low-spec device (realme RMX3630) this causes visible jank when a screen
// first renders text, and notably delays the keyboard/cursor appearance inside
// TextFields because the font is fetched as part of building the field.
//
// The permanent fix requires bundling the three font families used in this app:
//
//   • Inter         → https://fonts.google.com/specimen/Inter
//   • Baloo Bhai 2  → https://fonts.google.com/specimen/Baloo+Bhai+2
//   • Baloo 2       → https://fonts.google.com/specimen/Baloo+2
//
// Download each family as a ZIP, extract the .ttf files you need, then place
// them under:
//
//   assets/fonts/Inter/
//     Inter-Regular.ttf, Inter-Medium.ttf, Inter-SemiBold.ttf,
//     Inter-Bold.ttf
//   assets/fonts/BalooBhai2/
//     BalooBhai2-Regular.ttf, BalooBhai2-Medium.ttf,
//     BalooBhai2-SemiBold.ttf, BalooBhai2-Bold.ttf
//   assets/fonts/Baloo2/
//     Baloo2-Regular.ttf, Baloo2-Medium.ttf,
//     Baloo2-SemiBold.ttf, Baloo2-Bold.ttf
//
// Then declare them in pubspec.yaml under `flutter:` and add the asset paths.
// Once the font files are on disk and pubspec is updated, UNCOMMENT the line:
//
//   GoogleFonts.config.allowRuntimeFetching = false;
//
// IMPORTANT: Do NOT uncomment that line before the .ttf files are present —
// doing so would silently fall back to Roboto for every text widget.
//
// For now we pre-warm the three families asynchronously so that the font
// network requests fire in the background at startup rather than blocking the
// first build of each screen.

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

  // UNCOMMENT the next line ONLY after you have added the .ttf font files
  // to assets/fonts/ and declared them in pubspec.yaml (see note above).
  // GoogleFonts.config.allowRuntimeFetching = false;

  // Pre-warm the three font families used in the app.  Fires async HTTP
  // requests at launch so the fonts are likely cached by the time the first
  // screen renders them, reducing (but not eliminating) first-use fallback
  // to Roboto on fresh installs.  Bundling the .ttf files (see note above)
  // is the only way to fully eliminate the network-dependent jank.
  _prewarmFonts();

  runApp(const ProviderScope(child: SnafApp()));
}

/// Kick off font downloads in the background immediately after startup.
/// Results are stored in the google_fonts disk cache; subsequent app launches
/// serve from cache without any network access.
void _prewarmFonts() {
  // Ignore the futures — we only care that the HTTP requests are in-flight
  // before the first frame is committed.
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
  // Guards against stacking a second update/announcement dialog when the user
  // returns to the app while a previous dialog is still open.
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

  // ── App lifecycle ─────────────────────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState == AppLifecycleState.resumed) {
      // Refetch /app/status on every foreground resume so the UI reacts to
      // changes an admin made while the app was in the background.
      ref.invalidate(appStatusNotifierProvider);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      if (ref.read(currentDayProvider) != today) {
        ref.read(currentDayProvider.notifier).state = today;
        ref.invalidate(nutritionMonthProvider);
      }
    }
  }

  // ── Dialog presentation ───────────────────────────────────────────────────────

  /// Called whenever [appStatusNotifierProvider] emits a new [AppStatus] or the
  /// auth state changes.  Shows the appropriate dialog(s) via
  /// [rootNavigatorKey], which guarantees a valid BuildContext even when
  /// called from a lifecycle callback.
  void _evaluateDialogs() {
    final status = ref.read(appStatusNotifierProvider).valueOrNull;
    if (status == null) return;

    // Do not show dialogs while maintenance is active — the blocker screen
    // occupies the full UI and dialogs stacking on top would be confusing.
    if (status.maintenance.active) return;

    final context = rootNavigatorKey.currentContext;
    if (context == null || !context.mounted) return;

    // Update dialog takes priority.  Announcement is skipped when an update
    // dialog is shown; it will be evaluated again on the next resume.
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

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    // React to every resolved app status update.  Maintenance state is handled
    // by the router redirect; dialogs (update/announcement) are handled here.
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

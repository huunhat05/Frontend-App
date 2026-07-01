import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/models/app_status.dart';
import 'navigation/app_router.dart';
import 'providers/app_status_provider.dart';
import 'theme/app_theme.dart';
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
    }
  }

  // ── Dialog presentation ───────────────────────────────────────────────────────

  /// Called whenever [appStatusNotifierProvider] emits a new [AppStatus].
  /// Shows the appropriate dialog(s) via [rootNavigatorKey], which guarantees
  /// a valid BuildContext even when called from a lifecycle callback.
  void _handleAppStatus(AppStatus status) {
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

    // Announcement — once per day per id, dedup handled here before showing.
    final announcement = status.announcement;
    if (announcement.hasAnnouncement &&
        announcement.id != null &&
        !_announcementDialogVisible) {
      _maybeShowAnnouncement(context, announcement);
    }
  }

  Future<void> _maybeShowAnnouncement(
    BuildContext context,
    Announcement announcement,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'announcement_shown_${announcement.id}';
    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    // Already shown today for this id — skip.
    if (prefs.getString(key) == todayStr) return;

    // Mark as shown BEFORE displaying so rapid resumes (e.g. user switches
    // away and back) cannot race and show two dialogs with the same id.
    await prefs.setString(key, todayStr);

    if (!context.mounted) return;

    _announcementDialogVisible = true;
    await showDialog<void>(
      context: context,
      builder: (_) => AnnouncementDialog(announcement: announcement),
    );
    _announcementDialogVisible = false;
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    // React to every resolved app status update.  Maintenance state is handled
    // by the router redirect; dialogs (update/announcement) are handled here.
    ref.listen<AsyncValue<AppStatus>>(
      appStatusNotifierProvider,
      (_, next) => next.whenData(_handleAppStatus),
    );

    return MaterialApp.router(
      title: 'Snaf',
      theme: AppTheme.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}

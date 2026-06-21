import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'navigation/app_router.dart';
import 'theme/app_theme.dart';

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

class SnafApp extends ConsumerWidget {
  const SnafApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Snaf',
      theme: AppTheme.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}

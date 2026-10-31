// ignore_for_file: prefer_const_constructors
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snaf/data/models/app_status.dart';
import 'package:snaf/data/models/health_profile.dart';
import 'package:snaf/navigation/navigation_types.dart';
import 'package:snaf/navigation/redirect_logic.dart';

AppStatus _status({bool active = false, bool allowLogin = false}) => AppStatus(
      maintenance: MaintenanceStatus(
        active: active,
        message: null,
        allowLogin: allowLogin,
      ),
      announcement: const Announcement(
        hasAnnouncement: false,
        id: null,
        title: null,
        message: null,
        actionUrl: null,
      ),
    );

HealthProfile _profile({required bool completed}) => HealthProfile(
      fullName: null,
      email: 'a@b.c',
      dob: null,
      age: null,
      gender: null,
      heightCm: null,
      weightKg: null,
      activityLevel: null,
      goal: null,
      targetWeightKg: null,
      completed: completed,
      targets: null,
    );

const AsyncValue<bool> _yes = AsyncData(true);
const AsyncValue<bool> _no = AsyncData(false);
const AsyncValue<bool> _loadingBool = AsyncLoading();
const AsyncValue<AppStatus> _statusLoading = AsyncLoading();

class _Case {
  final String name;
  final String path;
  final AsyncValue<bool> auth;
  final AsyncValue<bool> onboarding;
  final AsyncValue<AppStatus>? status;
  final AsyncValue<HealthProfile?>? profile;
  final String? expected;

  _Case(
    this.name,
    this.path,
    this.expected, {
    this.auth = _yes,
    this.onboarding = _yes,
    this.status,
    this.profile,
  });
}

void main() {
  final cases = <_Case>[
    // ── Loading auth / onboarding ──
    _Case('auth dang tai -> giu nguyen', AppRoutes.mainHome, null,
        auth: _loadingBool),
    _Case('onboarding dang tai -> giu nguyen', AppRoutes.mainHome, null,
        onboarding: _loadingBool),
    _Case('auth dang tai + bao tri -> van giu nguyen', AppRoutes.mainHome, null,
        auth: _loadingBool, status: AsyncData(_status(active: true))),

    // ── Maintenance ──
    _Case('bao tri bat, khong allowLogin, o home -> maintenance',
        AppRoutes.mainHome, AppRoutes.maintenance,
        status: AsyncData(_status(active: true))),
    _Case('bao tri bat, khong allowLogin, o login -> maintenance',
        AppRoutes.authLogin, AppRoutes.maintenance,
        auth: _no, status: AsyncData(_status(active: true))),
    _Case('bao tri bat, o maintenance -> o lai', AppRoutes.maintenance, null,
        status: AsyncData(_status(active: true))),
    _Case('bao tri bat, allowLogin, o login -> cho phep', AppRoutes.authLogin,
        null,
        auth: _no, status: AsyncData(_status(active: true, allowLogin: true))),
    _Case('bao tri bat, allowLogin, o home -> maintenance', AppRoutes.mainHome,
        AppRoutes.maintenance,
        status: AsyncData(_status(active: true, allowLogin: true))),
    _Case('bao tri bat, allowLogin, o maintenance -> o lai',
        AppRoutes.maintenance, null,
        status: AsyncData(_status(active: true, allowLogin: true))),
    _Case('bao tri tat, o maintenance, chua dang nhap -> welcome',
        AppRoutes.maintenance, AppRoutes.authWelcome,
        auth: _no, status: AsyncData(_status())),
    _Case('bao tri tat, o maintenance, chua onboarding -> onboarding',
        AppRoutes.maintenance, AppRoutes.onboarding,
        onboarding: _no, status: AsyncData(_status())),
    _Case('bao tri tat, o maintenance, da dang nhap -> home',
        AppRoutes.maintenance, AppRoutes.mainHome,
        status: AsyncData(_status())),
    _Case('status dang tai, o maintenance -> cho', AppRoutes.maintenance, null,
        status: _statusLoading),
    _Case('status loi, o maintenance -> cho', AppRoutes.maintenance, null,
        status: AsyncError('x', StackTrace.empty)),
    _Case('status loi, o home -> khong chan', AppRoutes.mainHome, null,
        status: AsyncError('x', StackTrace.empty)),
    _Case('status dang tai, o home -> khong chan', AppRoutes.mainHome, null,
        status: _statusLoading),

    // ── Chua dang nhap ──
    _Case('chua dang nhap -> ve welcome', AppRoutes.mainHome,
        AppRoutes.authWelcome,
        auth: _no),
    _Case('chua dang nhap, vao onboarding -> ve welcome', AppRoutes.onboarding,
        AppRoutes.authWelcome,
        auth: _no),
    _Case('chua dang nhap, vao profile setup -> ve welcome',
        AppRoutes.profileSetup, AppRoutes.authWelcome,
        auth: _no),
    _Case('chua dang nhap, o login -> cho phep', AppRoutes.authLogin, null,
        auth: _no),
    _Case('chua dang nhap, o signup -> cho phep', AppRoutes.authSignup, null,
        auth: _no),
    _Case('auth loi (khong value) -> coi nhu chua dang nhap',
        AppRoutes.mainHome, AppRoutes.authWelcome,
        auth: AsyncError('x', StackTrace.empty)),

    // ── Onboarding ──
    _Case('da dang nhap, chua onboarding, o home -> onboarding',
        AppRoutes.mainHome, AppRoutes.onboarding,
        onboarding: _no),
    _Case('da dang nhap, chua onboarding, o onboarding -> o lai',
        AppRoutes.onboarding, null,
        onboarding: _no),
    _Case('da dang nhap, chua onboarding, o login -> onboarding',
        AppRoutes.authLogin, AppRoutes.onboarding,
        onboarding: _no),

    // ── Profile gate ──
    _Case('profile dang tai -> dung yen o home', AppRoutes.mainHome, null,
        profile: const AsyncLoading()),
    _Case('profile dang tai, o login -> dung yen (chua day ve home)',
        AppRoutes.authLogin, null,
        profile: const AsyncLoading()),
    _Case('profile chua hoan thanh, o home -> profile setup',
        AppRoutes.mainHome, AppRoutes.profileSetup,
        profile: AsyncData(_profile(completed: false))),
    _Case('profile chua hoan thanh, o login -> profile setup',
        AppRoutes.authLogin, AppRoutes.profileSetup,
        profile: AsyncData(_profile(completed: false))),
    _Case('profile chua hoan thanh, o setup -> o lai', AppRoutes.profileSetup,
        null,
        profile: AsyncData(_profile(completed: false))),
    _Case('profile da hoan thanh, o setup -> o lai', AppRoutes.profileSetup,
        null,
        profile: AsyncData(_profile(completed: true))),
    _Case('profile loi mang, o home -> cho vao', AppRoutes.mainHome, null,
        profile: AsyncError('x', StackTrace.empty)),
    _Case('profile loi mang, o login -> ve home', AppRoutes.authLogin,
        AppRoutes.mainHome,
        profile: AsyncError('x', StackTrace.empty)),
    _Case('profile null (data), o home -> cho vao', AppRoutes.mainHome, null,
        profile: const AsyncData(null)),

    // ── Da dang nhap + onboarding + profile ok ──
    _Case('da dang nhap, o login -> home', AppRoutes.authLogin,
        AppRoutes.mainHome),
    _Case('da dang nhap, o welcome -> home', AppRoutes.authWelcome,
        AppRoutes.mainHome),
    _Case('da dang nhap, o onboarding -> home', AppRoutes.onboarding,
        AppRoutes.mainHome),
    _Case('da dang nhap, o / -> home', '/', AppRoutes.mainHome),
    _Case('da dang nhap, o /main -> home', '/main', AppRoutes.mainHome),
    _Case('da dang nhap, o stats -> o lai', AppRoutes.mainStats, null),
    _Case('da dang nhap, o profile edit -> o lai', AppRoutes.profileEdit, null),
    _Case('da dang nhap, o pro -> o lai', AppRoutes.pro, null),
  ];

  group('resolveRedirect', () {
    for (final c in cases) {
      test(c.name, () {
        final result = resolveRedirect(
          authState: c.auth,
          onboardingState: c.onboarding,
          appStatusState: c.status ?? AsyncData(_status()),
          profileAsync: c.profile ?? AsyncData(_profile(completed: true)),
          path: c.path,
        );
        expect(result, c.expected);
      });
    }
  });
}

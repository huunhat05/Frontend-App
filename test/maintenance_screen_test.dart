import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:snaf/data/models/app_status.dart';
import 'package:snaf/data/repositories/app_status_repository.dart';
import 'package:snaf/providers/app_status_provider.dart';
import 'package:snaf/screens/app_status/maintenance_screen.dart';
import 'package:snaf/widgets/neu/neu.dart';

class _FakeRepo implements AppStatusRepository {
  _FakeRepo(this.next);
  Object Function() next;  // AppStatus hoặc ném lỗi
  int calls = 0;

  @override
  Future<AppStatus> fetchStatus({String? currentVersion}) async {
    calls++;
    final v = next();
    return v as AppStatus;
  }
}

AppStatus _status({required bool active}) => AppStatus(
      maintenance: MaintenanceStatus(active: active, message: 'm', allowLogin: false),
      update: null,
      announcement: const Announcement(
        hasAnnouncement: false,
        id: null,
        title: null,
        message: null,
        actionUrl: null,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PackageInfo.setMockInitialValues(
    appName: 'Snaf',
    packageName: 'x',
    version: '1.0.0',
    buildNumber: '1',
    buildSignature: '',
  );

  Widget host(_FakeRepo repo) => ProviderScope(
        overrides: [appStatusRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: MaintenanceScreen()),
      );

  testWidgets('Thử lại refetches status; button >= 44px', (tester) async {
    final repo = _FakeRepo(() => _status(active: true));
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    final before = repo.calls;

    final btn = find.text('Thử lại');
    expect(btn, findsOneWidget);
    final size = tester.getSize(find.byType(NeuButton).first);
    expect(size.height, greaterThanOrEqualTo(44));

    await tester.tap(btn);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(repo.calls, before + 1);
  });

  testWidgets('auto recheck fires ~30s and timer cancelled on dispose',
      (tester) async {
    final repo = _FakeRepo(() => _status(active: true));
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();
    final before = repo.calls;

    await tester.pump(const Duration(seconds: 36));
    await tester.pumpAndSettle();
    expect(repo.calls, greaterThan(before));

    await tester.pumpWidget(const SizedBox());
    final after = repo.calls;
    await tester.pump(const Duration(seconds: 120));
    expect(repo.calls, after);  // không rò timer
  });

  testWidgets('timer stops in background and restarts on resume',
      (tester) async {
    final repo = _FakeRepo(() => _status(active: true));
    await tester.pumpWidget(host(repo));
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final before = repo.calls;
    await tester.pump(const Duration(seconds: 120));
    expect(repo.calls, before);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 36));
    await tester.pumpAndSettle();
    expect(repo.calls, greaterThan(before));
  });

  test('network error keeps maintenance state', () async {
    var fail = false;
    final repo = _FakeRepo(() {
      if (fail) throw Exception('offline');
      return _status(active: true);
    });
    final container = ProviderContainer(
      overrides: [appStatusRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    final sub = container.listen(appStatusNotifierProvider, (_, __) {});
    addTearDown(sub.close);
    expect((await container.read(appStatusNotifierProvider.future)).maintenance.active,
        isTrue);
    fail = true;
    final s = await container.refresh(appStatusNotifierProvider.future);
    expect(s.maintenance.active, isTrue);
  });
}

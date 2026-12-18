import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:id8nxt_task/core/permissions/permission_gate.dart';
import 'package:id8nxt_task/core/permissions/permission_service.dart';

/// Stands in for the system dialogs: [onRequest] is what the user answers.
class FakePermissions implements PermissionService {
  FakePermissions(this.state, {this.onRequest});

  Map<AppPermission, PermissionResult> state;
  Map<AppPermission, PermissionResult>? onRequest;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<Map<AppPermission, PermissionResult>> check() async => state;

  @override
  Future<Map<AppPermission, PermissionResult>> request() async {
    requests++;
    if (onRequest != null) state = onRequest!;
    return state;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

const _none = {
  AppPermission.camera: PermissionResult.denied,
  AppPermission.location: PermissionResult.denied,
};
const _all = {
  AppPermission.camera: PermissionResult.granted,
  AppPermission.location: PermissionResult.granted,
};

void main() {
  Future<void> pumpGate(WidgetTester tester, FakePermissions p) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PermissionGate(service: p, child: const Text('VISITS')),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('already allowed: the app opens straight away', (tester) async {
    final p = FakePermissions(_all);
    await pumpGate(tester, p);
    expect(find.text('VISITS'), findsOneWidget);
    expect(p.requests, 0);
  });

  testWidgets('first launch asks at once; allowing both opens the app', (
    tester,
  ) async {
    final p = FakePermissions(_none, onRequest: _all);
    await pumpGate(tester, p);
    expect(p.requests, 1);
    expect(find.text('VISITS'), findsOneWidget);
  });

  testWidgets('if one is refused the app stays closed; Allow asks again', (
    tester,
  ) async {
    final p = FakePermissions(
      _none,
      onRequest: {
        AppPermission.camera: PermissionResult.granted,
        AppPermission.location: PermissionResult.denied,
      },
    );
    await pumpGate(tester, p);
    expect(find.text('VISITS'), findsNothing);
    expect(find.byKey(const Key('Camera-allowed')), findsOneWidget);
    expect(find.byKey(const Key('Location-missing')), findsOneWidget);

    p.onRequest = _all;
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(p.requests, 2);
    expect(find.text('VISITS'), findsOneWidget);
  });

  testWidgets('turned off for good: Open Settings, then returning opens it', (
    tester,
  ) async {
    final p = FakePermissions({
      AppPermission.camera: PermissionResult.permanentlyDenied,
      AppPermission.location: PermissionResult.granted,
    });
    await pumpGate(tester, p);
    expect(p.requests, 0, reason: 'the system will not show the dialog');
    await tester.tap(find.text('Open Settings'));
    await tester.pumpAndSettle();
    expect(p.settingsOpened, 1);

    // The user allows the camera in Settings and comes back.
    p.state = _all;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('VISITS'), findsOneWidget);
  });
}

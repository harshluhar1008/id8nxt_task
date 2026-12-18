import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_local_provider.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/presentation/bloc/visits_bloc.dart';
import 'package:id8nxt_task/features/visits/presentation/pages/visits_page.dart';
import 'package:id8nxt_task/app.dart';
import 'package:id8nxt_task/core/utils/date_format.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_remote_provider.dart';
import 'package:id8nxt_task/features/visits/data/repositories/visit_repository.dart';
import 'package:id8nxt_task/features/visits/data/providers/photo_provider.dart';

import '../../../../helpers/test_doubles.dart';

void main() {
  late FakeVisitRemoteProvider api;
  late VisitRepository repo;
  late FakePhotoProvider photos;
  late FakeLocationProvider gps;

  final synced = find.byIcon(Icons.check_circle);
  final notSynced = find.byIcon(Icons.error_outline);

  Future<void> pumpApp(WidgetTester tester) async {
    // A typical phone screen (360 x 800 logical pixels).
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    api = FakeVisitRemoteProvider(
      failureRate: 0,
      latency: const Duration(milliseconds: 50),
    );
    repo = VisitRepository(local: InMemoryVisitLocalProvider(), remote: api);
    photos = FakePhotoProvider();
    gps = FakeLocationProvider(
      next: const GeoPoint(
        latitude: 21.170240,
        longitude: 72.831062,
        accuracyMeters: 12,
      ),
    );
    await tester.pumpWidget(
      FieldVisitsApp(
        repository: repo,
        simulator: api,
        photoProvider: photos,
        locationProvider: gps,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> goOffline(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('network-toggle')));
    await tester.pump();
  }

  /// Scrolls the Add Visit form to a button, as an agent would, and taps it.
  Future<void> tapFormButton(WidgetTester tester, String key) async {
    // Close the keyboard first, as an agent would before scrolling.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(Key(key)),
      find.byType(ListView).last, // the form, not the list behind it
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
  }

  Future<void> logVisit(WidgetTester tester, String shop) async {
    await tester.tap(find.byKey(const Key('add-visit-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('shop-field')), shop);
    await tester.tap(find.byKey(const Key('outcome-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Order placed').last);
    await tester.pumpAndSettle();
    await tapFormButton(tester, 'save-button');
    await tester.pump(); // save + pop
    await tester.pumpAndSettle();
  }

  Future<void> openSyncStatus(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('sync-status-button')));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the empty state on first launch', (tester) async {
    await pumpApp(tester);
    expect(find.text('Visits'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('No visits logged today'), findsOneWidget);
    expect(find.byKey(const Key('sync-banner')), findsNothing);
    await repo.dispose();
  });

  testWidgets('the form will not save without shop name and outcome', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('add-visit-button')));
    await tester.pumpAndSettle();
    expect(find.text('Add Visit'), findsOneWidget);
    await tapFormButton(tester, 'save-button');
    await tester.pumpAndSettle(); // scrolls back up to the errors
    expect(find.text('Enter the shop name'), findsOneWidget);
    expect(find.text('Choose an outcome'), findsOneWidget);
    await repo.dispose();
  });

  testWidgets('Cancel closes the form without saving', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('add-visit-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('shop-field')), 'Ravi');
    await tapFormButton(tester, 'cancel-button');
    await tester.pumpAndSettle();
    expect(find.text('No visits logged today'), findsOneWidget);
    expect(repo.current.visits, isEmpty);
    await repo.dispose();
  });

  testWidgets('a visit logged with signal shows as synced', (tester) async {
    await pumpApp(tester);
    await logVisit(tester, 'Ravi Stores');
    expect(find.text('Ravi Stores'), findsOneWidget);
    expect(find.text('Order placed'), findsOneWidget);
    expect(synced, findsOneWidget);
    await repo.dispose();
  });

  testWidgets(
    'without signal the visit stays "Not synced" until Sync is tapped',
    (tester) async {
      await pumpApp(tester);
      await goOffline(tester);

      await logVisit(tester, 'Patel Kirana');
      expect(find.text('Patel Kirana'), findsOneWidget);
      expect(notSynced, findsOneWidget);
      expect(find.textContaining('not synced yet'), findsOneWidget);

      // Signal back: it stays unsynced until the agent taps Sync.
      await tester.tap(find.byKey(const Key('network-toggle')));
      await tester.pumpAndSettle();
      expect(notSynced, findsOneWidget);
      expect(api.received, isEmpty);

      await tester.tap(find.byKey(const Key('banner-sync-button')));
      await tester.pumpAndSettle();
      expect(synced, findsOneWidget);
      expect(find.byKey(const Key('sync-banner')), findsNothing);
      await repo.dispose();
    },
  );

  testWidgets(
    'sync status screen lists failed visits and Sync now sends them',
    (tester) async {
      await pumpApp(tester);
      await goOffline(tester);
      await logVisit(tester, 'Shah Traders');

      await openSyncStatus(tester);
      expect(find.text('Sync Status'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('FAILED UPLOADS (1)'), findsOneWidget);
      expect(find.text('Shah Traders'), findsOneWidget);
      expect(find.textContaining('No connection · 1 attempt'), findsOneWidget);
      expect(find.text('Last synced: not yet'), findsOneWidget);

      // Signal back on from this screen: still queued until Sync now.
      await tester.tap(find.byKey(const Key('network-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Online'), findsOneWidget);
      expect(find.text('Shah Traders'), findsOneWidget);

      await tester.tap(find.byKey(const Key('sync-now-button')));
      await tester.pumpAndSettle();
      expect(find.text('Nothing waiting'), findsOneWidget);
      expect(find.text('Shah Traders'), findsNothing);
      expect(api.received, hasLength(1));
      await repo.dispose();
    },
  );

  testWidgets('Retry on one failed visit sends only that visit', (
    tester,
  ) async {
    await pumpApp(tester);
    await goOffline(tester);
    await logVisit(tester, 'Shop A');
    await logVisit(tester, 'Shop B');
    await tester.tap(find.byKey(const Key('network-toggle')));
    await tester.pump();

    await openSyncStatus(tester);
    expect(find.text('FAILED UPLOADS (2)'), findsOneWidget);
    final shopA = repo.current.visits.firstWhere((v) => v.shopName == 'Shop A');
    await tester.tap(find.byKey(Key('retry-${shopA.id}')));
    await tester.pumpAndSettle();

    expect(find.text('FAILED UPLOADS (1)'), findsOneWidget);
    expect(find.text('Shop A'), findsNothing);
    expect(find.text('Shop B'), findsOneWidget);
    expect(api.received.keys, [shopA.id]);
    await repo.dispose();
  });

  testWidgets('date arrows move to yesterday and back, never past today', (
    tester,
  ) async {
    await pumpApp(tester);
    await logVisit(tester, 'Ravi Stores');
    final nextButton = find.descendant(
      of: find.byKey(const Key('next-day')),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(nextButton).onPressed, isNull);

    await tester.tap(find.byKey(const Key('previous-day')));
    await tester.pumpAndSettle();
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('No visits on this day'), findsOneWidget);

    await tester.tap(find.byKey(const Key('next-day')));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Ravi Stores'), findsOneWidget);
    await repo.dispose();
  });

  testWidgets('a shop-front photo is attached and shown on the card', (
    tester,
  ) async {
    await pumpApp(tester);
    photos.nextPath = '/no/such/dir/shop.jpg'; // shows the fallback icon
    await tester.tap(find.byKey(const Key('add-visit-button')));
    await tester.pumpAndSettle();
    expect(find.text('PHOTO (0/1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('camera-button')));
    await tester.pumpAndSettle();
    expect(photos.requests, [PhotoSource.camera]);
    expect(find.text('PHOTO (1/1)'), findsOneWidget);
    expect(find.byKey(const Key('photo-preview')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('shop-field')), 'Patel Kirana');
    await tester.tap(find.byKey(const Key('outcome-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Order placed').last);
    await tester.pumpAndSettle();
    await tapFormButton(tester, 'save-button');
    await tester.pump();
    await tester.pumpAndSettle();

    expect(repo.current.visits.single.photoPath, '/no/such/dir/shop.jpg');
    expect(find.byKey(const Key('visit-photo')), findsOneWidget);
    await repo.dispose();
  });

  testWidgets('a photo can be removed, and a camera error is explained', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('add-visit-button')));
    await tester.pumpAndSettle();

    photos.nextPath = '/no/such/dir/shop.jpg';
    await tester.tap(find.byKey(const Key('gallery-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('remove-photo')));
    await tester.pumpAndSettle();
    expect(find.text('PHOTO (0/1)'), findsOneWidget);
    expect(find.byKey(const Key('photo-preview')), findsNothing);

    photos.fail = true;
    await tester.tap(find.byKey(const Key('camera-button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not open the camera'), findsOneWidget);
    expect(find.text('PHOTO (0/1)'), findsOneWidget);
    await repo.dispose();
  });

  testWidgets('the visit date can be changed, and the list shows that day', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('add-visit-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('shop-field')), 'Shah Traders');
    await tester.tap(find.byKey(const Key('outcome-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Follow-up needed').last);
    await tester.pumpAndSettle();

    // Date picker: switch to typing, enter yesterday; keep the time.
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    await tester.tap(find.byKey(const Key('datetime-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      '${yesterday.month.toString().padLeft(2, '0')}/'
      '${yesterday.day.toString().padLeft(2, '0')}/${yesterday.year}',
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK')); // time picker
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('datetime-text'))).data,
      contains(formatDate(yesterday)),
    );

    await tapFormButton(tester, 'save-button');
    await tester.pump();
    await tester.pumpAndSettle();

    expect(isSameDay(repo.current.visits.single.createdAt, yesterday), isTrue);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Shah Traders'), findsOneWidget);
    await repo.dispose();
  });

  testWidgets('the back arrow on Add Visit leaves without saving', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('add-visit-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('shop-field')), 'Ravi');
    await tester.tap(find.byKey(const Key('back-button')));
    await tester.pumpAndSettle();
    expect(find.text('Visits'), findsOneWidget);
    expect(repo.current.visits, isEmpty);
    await repo.dispose();
  });

  testWidgets('calendar jumps to a day; time filter narrows the list', (
    tester,
  ) async {
    await pumpApp(tester);
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day - 3);
    for (final (shop, hour) in [('Morning', 10), ('Afternoon', 15)]) {
      await repo.addVisit(
        shopName: shop,
        outcome: VisitOutcome.noOrder,
        note: '',
        visitedAt: DateTime(day.year, day.month, day.day, hour),
      );
    }
    await tester.pumpAndSettle();

    // Calendar: type the date three days ago.
    await tester.tap(find.byKey(const Key('pick-day')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      '${day.month.toString().padLeft(2, '0')}/'
      '${day.day.toString().padLeft(2, '0')}/${day.year}',
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text(formatDate(day)), findsNWidgets(2)); // bar + button
    expect(find.text('Morning'), findsOneWidget);
    expect(find.text('Afternoon'), findsOneWidget);

    // Time filter 2 PM - 6 PM (given backwards: it is swapped).
    tester
        .element(find.byType(VisitsPage))
        .read<VisitsBloc>()
        .add(const VisitsTimeFilterSet(fromMinute: 18 * 60, toMinute: 14 * 60));
    await tester.pumpAndSettle();
    expect(find.text('2:00 PM – 6:00 PM'), findsOneWidget);
    expect(find.text('Morning'), findsNothing);
    expect(find.text('Afternoon'), findsOneWidget);

    // The filter stays on another day, which has nothing in that range.
    await tester.tap(find.byKey(const Key('next-day')));
    await tester.pumpAndSettle();
    expect(find.text('No visits in this time range'), findsOneWidget);
    await tester.tap(find.byKey(const Key('previous-day')));
    await tester.pumpAndSettle();

    // Clear it.
    await tester.tap(find.byTooltip('Clear time filter'));
    await tester.pumpAndSettle();
    expect(find.text('All day'), findsOneWidget);
    expect(find.text('Morning'), findsOneWidget);
    expect(find.text('Afternoon'), findsOneWidget);
    await repo.dispose();
  });

  testWidgets('the GPS position is read on the form and shown on the card', (
    tester,
  ) async {
    await pumpApp(tester);
    await logVisit(tester, 'Patel Kirana');
    expect(gps.calls, 1);
    expect(repo.current.visits.single.location?.latitude, 21.170240);
    expect(find.text('21.170240, 72.831062'), findsOneWidget); // on the card
    await repo.dispose();
  });

  testWidgets('a GPS error is explained, refresh tries again', (tester) async {
    await pumpApp(tester);
    gps.error = 'Location is turned off on this phone';
    await tester.tap(find.byKey(const Key('add-visit-button')));
    await tester.pumpAndSettle();
    expect(find.text('Location is turned off on this phone'), findsOneWidget);

    gps.error = null;
    await tester.ensureVisible(find.byKey(const Key('refresh-location')));
    await tester.tap(find.byKey(const Key('refresh-location')));
    await tester.pumpAndSettle();
    expect(gps.calls, 2);
    expect(find.text('21.170240, 72.831062'), findsOneWidget);
    expect(find.textContaining('Accurate'), findsNothing);
    await repo.dispose();
  });
}

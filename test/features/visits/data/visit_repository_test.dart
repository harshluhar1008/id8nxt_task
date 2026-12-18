import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_local_provider.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/data/repositories/visit_repository.dart';

import '../../../helpers/test_doubles.dart';

void main() {
  final start = DateTime(2026, 12, 18, 9);

  VisitRepository makeRepo(
    FakeAsync async,
    VisitLocalProvider store,
    ScriptedApi api,
  ) {
    return VisitRepository(
      local: store,
      remote: api,
      clock: () => start.add(async.elapsed),
    );
  }

  Future<Visit> add(VisitRepository repo, [String shop = 'Ravi Stores']) => repo
      .addVisit(shopName: shop, outcome: VisitOutcome.orderPlaced, note: '');

  test('a new visit is saved on the phone, then synced', () {
    fakeAsync((async) {
      final store = InMemoryVisitLocalProvider();
      final api = ScriptedApi();
      final repo = makeRepo(async, store, api)..load();
      async.flushMicrotasks();

      add(repo);
      async.flushMicrotasks();

      expect(api.calls, hasLength(1));
      expect(repo.current.visits.single.status, SyncStatus.synced);
      // And the synced status is on disk too.
      store.loadAll().then((saved) {
        expect(saved.single.status, SyncStatus.synced);
      });
      async.flushMicrotasks();
      repo.dispose();
    });
  });

  test('a failed upload is kept as failed and NOT retried on its own', () {
    fakeAsync((async) {
      final api = ScriptedApi()..online = false;
      final repo = makeRepo(async, InMemoryVisitLocalProvider(), api)..load();
      async.flushMicrotasks();

      add(repo);
      async.flushMicrotasks();

      final visit = repo.current.visits.single;
      expect(visit.status, SyncStatus.failed);
      expect(visit.attempts, 1);
      expect(visit.lastError, 'No connection');
      expect(async.pendingTimers, isEmpty, reason: 'no retry scheduled');

      // Signal comes back and time passes: still nothing is sent.
      api.online = true;
      async.elapse(const Duration(minutes: 10));
      expect(api.calls, hasLength(1));
      expect(repo.current.visits.single.status, SyncStatus.failed);
      repo.dispose();
    });
  });

  test('the Sync button (syncPending) sends failed visits', () {
    fakeAsync((async) {
      final api = ScriptedApi()..online = false;
      final repo = makeRepo(async, InMemoryVisitLocalProvider(), api)..load();
      async.flushMicrotasks();
      add(repo);
      async.flushMicrotasks();

      api.online = true;
      repo.syncPending();
      async.flushMicrotasks();
      final visit = repo.current.visits.single;
      expect(visit.status, SyncStatus.synced);
      expect(visit.lastError, isNull);
      expect(repo.current.lastSyncedAt, isNotNull);
      repo.dispose();
    });
  });

  test('saving a new visit does not re-send older failed ones', () {
    fakeAsync((async) {
      final api = ScriptedApi()..online = false;
      final repo = makeRepo(async, InMemoryVisitLocalProvider(), api)..load();
      async.flushMicrotasks();
      add(repo, 'Old');
      async.flushMicrotasks();

      api.online = true;
      add(repo, 'New');
      async.flushMicrotasks();

      final byShop = {for (final v in repo.current.visits) v.shopName: v};
      expect(byShop['New']!.status, SyncStatus.synced);
      expect(byShop['Old']!.status, SyncStatus.failed);
      expect(api.calls, hasLength(2), reason: 'Old once, New once');
      repo.dispose();
    });
  });

  test('unsynced visits survive a restart and wait for Sync', () {
    fakeAsync((async) {
      final store = InMemoryVisitLocalProvider();
      final offline = ScriptedApi()..online = false;
      final first = makeRepo(async, store, offline)..load();
      async.flushMicrotasks();
      add(first, 'Shop A');
      add(first, 'Shop B');
      async.flushMicrotasks();
      first.dispose(); // app killed

      final online = ScriptedApi();
      final second = makeRepo(async, store, online)..load();
      async.flushMicrotasks();

      expect(
        second.current.visits.map((v) => v.shopName),
        containsAll(['Shop A', 'Shop B']),
      );
      expect(online.calls, isEmpty, reason: 'nothing sent on launch');

      second.syncPending();
      async.flushMicrotasks();
      expect(second.current.visits.every((v) => v.isSynced), isTrue);
      expect(online.calls, hasLength(2));
      second.dispose();
    });
  });

  test('a visit stuck in "syncing" at shutdown waits, then Sync sends it', () {
    fakeAsync((async) {
      final store = InMemoryVisitLocalProvider();
      final slow = ScriptedApi(latency: const Duration(seconds: 30));
      final first = makeRepo(async, store, slow)..load();
      async.flushMicrotasks();
      add(first);
      async.flushMicrotasks();
      expect(first.current.visits.single.status, SyncStatus.syncing);
      first.dispose(); // killed mid-request

      final api = ScriptedApi();
      final second = makeRepo(async, store, api)..load();
      async.flushMicrotasks();
      expect(second.current.visits.single.status, SyncStatus.pending);
      second.syncPending();
      async.flushMicrotasks();
      expect(second.current.visits.single.status, SyncStatus.synced);
      async.elapse(const Duration(seconds: 30)); // let the old timer finish
      second.dispose();
    });
  });

  test('never uploads in parallel, and each visit is sent once', () {
    fakeAsync((async) {
      final api = ScriptedApi(latency: const Duration(seconds: 1));
      final repo = makeRepo(async, InMemoryVisitLocalProvider(), api)..load();
      async.flushMicrotasks();

      add(repo, 'A');
      add(repo, 'B');
      add(repo, 'C');
      repo.syncPending();
      async.elapse(const Duration(seconds: 10));

      expect(api.maxInFlight, 1);
      expect(api.calls.toSet(), hasLength(3));
      expect(api.calls, hasLength(3));
      expect(repo.current.visits.every((v) => v.isSynced), isTrue);
      repo.dispose();
    });
  });

  test('Retry on one visit (syncOne) sends only that visit', () {
    fakeAsync((async) {
      final api = ScriptedApi()..online = false;
      final repo = makeRepo(async, InMemoryVisitLocalProvider(), api)..load();
      async.flushMicrotasks();
      add(repo, 'A');
      add(repo, 'B');
      async.flushMicrotasks();
      final a = repo.current.visits.firstWhere((v) => v.shopName == 'A');
      api.calls.clear();

      api.online = true;
      repo.syncOne(a.id);
      async.flushMicrotasks();

      expect(api.calls, [a.id]);
      final byShop = {for (final v in repo.current.visits) v.shopName: v};
      expect(byShop['A']!.status, SyncStatus.synced);
      expect(byShop['B']!.status, SyncStatus.failed);
      expect(byShop['B']!.attempts, 1, reason: 'B was not tried again');
      repo.dispose();
    });
  });

  test('a failed visit counts its attempts and keeps the last error', () {
    fakeAsync((async) {
      final api = ScriptedApi()..online = false;
      final repo = makeRepo(async, InMemoryVisitLocalProvider(), api)..load();
      async.flushMicrotasks();
      add(repo);
      async.flushMicrotasks();

      repo.syncPending();
      async.flushMicrotasks();
      repo.syncPending();
      async.flushMicrotasks();

      final visit = repo.current.visits.single;
      expect(visit.status, SyncStatus.failed);
      expect(visit.attempts, 3);
      expect(visit.lastError, 'No connection');
      repo.dispose();
    });
  });

  test('the photo path is saved with the visit and survives a restart', () {
    fakeAsync((async) {
      final store = InMemoryVisitLocalProvider();
      final first = makeRepo(async, store, ScriptedApi()..online = false)
        ..load();
      async.flushMicrotasks();
      first.addVisit(
        shopName: 'Patel Kirana',
        outcome: VisitOutcome.orderPlaced,
        note: '',
        photoPath: '/photos/patel.jpg',
      );
      async.flushMicrotasks();
      first.dispose();

      final second = makeRepo(async, store, ScriptedApi())..load();
      async.flushMicrotasks();
      second.syncPending();
      async.flushMicrotasks();
      final visit = second.current.visits.single;
      expect(visit.photoPath, '/photos/patel.jpg');
      expect(visit.isSynced, isTrue, reason: 'status changes keep the photo');
      second.dispose();
    });
  });

  test('a visit can be logged for an earlier time, never a future one', () {
    fakeAsync((async) {
      final repo = makeRepo(async, InMemoryVisitLocalProvider(), ScriptedApi())
        ..load();
      async.flushMicrotasks();
      final earlier = start.subtract(const Duration(hours: 20));
      repo.addVisit(
        shopName: 'Earlier',
        outcome: VisitOutcome.noOrder,
        note: '',
        visitedAt: earlier,
      );
      repo.addVisit(
        shopName: 'Future',
        outcome: VisitOutcome.noOrder,
        note: '',
        visitedAt: start.add(const Duration(days: 1)),
      );
      async.flushMicrotasks();

      final byShop = {for (final v in repo.current.visits) v.shopName: v};
      expect(byShop['Earlier']!.createdAt, earlier);
      expect(byShop['Future']!.createdAt, start, reason: 'clamped to now');
      repo.dispose();
    });
  });

  test('the GPS position is saved with the visit and survives a restart', () {
    fakeAsync((async) {
      final store = InMemoryVisitLocalProvider();
      const here = GeoPoint(
        latitude: 21.170240,
        longitude: 72.831062,
        accuracyMeters: 12,
      );
      final first = makeRepo(async, store, ScriptedApi()..online = false)
        ..load();
      async.flushMicrotasks();
      first.addVisit(
        shopName: 'Patel Kirana',
        outcome: VisitOutcome.orderPlaced,
        note: '',
        location: here,
      );
      async.flushMicrotasks();
      first.dispose();

      final second = makeRepo(async, store, ScriptedApi())..load();
      async.flushMicrotasks();
      second.syncPending();
      async.flushMicrotasks();
      final visit = second.current.visits.single;
      expect(visit.location, here);
      expect(visit.isSynced, isTrue, reason: 'status changes keep it');
      second.dispose();
    });
  });

  test('if the phone cannot save, addVisit throws and nothing is sent', () {
    fakeAsync((async) {
      final store = BrokenStore()..failWrites = false;
      final api = ScriptedApi();
      final repo = makeRepo(async, store, api)..load();
      async.flushMicrotasks();

      store.failWrites = true;
      Object? error;
      add(repo).catchError((Object e) {
        error = e;
        return Visit.create(
          shopName: '',
          outcome: VisitOutcome.noOrder,
          note: '',
          now: start,
        );
      });
      async.flushMicrotasks();

      expect(error, isNotNull);
      expect(repo.current.visits, isEmpty);
      expect(api.calls, isEmpty);
      repo.dispose();
    });
  });
}

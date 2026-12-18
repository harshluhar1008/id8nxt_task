import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_local_provider.dart';

/// Runs against a real Hive database in a temporary folder.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hive_visits_test');
    Hive.init(dir.path);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<Box<Map>> openBox() =>
      Hive.openBox<Map>(HiveVisitLocalProvider.boxName);

  Visit visit(String id, {SyncStatus status = SyncStatus.pending}) => Visit(
    id: id,
    shopName: 'Shop $id',
    outcome: VisitOutcome.orderPlaced,
    note: 'note $id',
    createdAt: DateTime(2026, 12, 18, 10, 30),
    status: status,
    photoPath: '/photos/$id.jpg',
    location: const GeoPoint(
      latitude: 21.170240,
      longitude: 72.831062,
      accuracyMeters: 12,
    ),
  );

  test(
    'visits are saved and read back after the database is reopened',
    () async {
      await HiveVisitLocalProvider(await openBox())
          .saveAll([visit('a'), visit('b', status: SyncStatus.failed)]);
      await Hive.close(); // like the app being killed

      final loaded = await HiveVisitLocalProvider(await openBox()).loadAll();
      final byId = {for (final v in loaded) v.id: v};
      expect(byId.keys, unorderedEquals(['a', 'b']));
      expect(byId['b']!.status, SyncStatus.failed);
      expect(byId['a']!.photoPath, '/photos/a.jpg');
      expect(byId['a']!.location?.latitude, 21.170240);
    },
  );

  test('one entry per visit; only changed visits are written', () async {
    final box = await openBox();
    final store = HiveVisitLocalProvider(box);
    await store.saveAll([visit('a'), visit('b')]);
    expect(box.keys, unorderedEquals(['a', 'b']));

    final writes = <Object?>[];
    final sub = box.watch().listen((e) => writes.add(e.key));
    await store.saveAll([visit('a', status: SyncStatus.synced), visit('b')]);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    expect(writes, ['a'], reason: 'b did not change');
    expect(box.get('a')!['status'], 'synced');
  });

  test('a visit missing from the list is deleted', () async {
    final box = await openBox();
    final store = HiveVisitLocalProvider(box);
    await store.saveAll([visit('a'), visit('b')]);
    await store.saveAll([visit('a')]);
    expect(box.keys, ['a']);
  });

  test(
    'visits from the old SharedPreferences storage are moved once',
    () async {
      var legacy = jsonEncode([visit('old').toJson()]);
      var cleared = 0;
      Future<String?> read() async => legacy;
      Future<void> clear() async {
        cleared++;
        legacy = 'should not be read again';
      }

      final store = HiveVisitLocalProvider(
        await openBox(),
        readLegacy: read,
        clearLegacy: clear,
      );
      final loaded = await store.loadAll();
      expect(loaded.single.id, 'old');
      expect(loaded.single.shopName, 'Shop old');
      expect(cleared, 1);

      // Next launch: Hive already has the data, the old storage is not read.
      final again = await HiveVisitLocalProvider(
        await openBox(),
        readLegacy: read,
        clearLegacy: clear,
      ).loadAll();
      expect(again.single.id, 'old');
      expect(cleared, 1);
    },
  );
}

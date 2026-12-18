import 'dart:convert';

import 'package:hive_ce/hive.dart';

import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';

/// Durable storage for visits on the phone.
abstract class VisitLocalProvider {
  Future<List<Visit>> loadAll();
  Future<void> saveAll(List<Visit> visits);
}

/// Keeps visits in a Hive box (`hive_ce`): one entry per visit, keyed by
/// the visit id, stored as a plain map (no generated adapters).
///
/// Saving writes only the visits that changed and deletes the ones that are
/// gone, instead of rewriting everything.
class HiveVisitLocalProvider implements VisitLocalProvider {
  HiveVisitLocalProvider(this._box, {this.readLegacy, this.clearLegacy});

  static const boxName = 'visits';

  final Box<Map> _box;

  /// One-time move from the old SharedPreferences storage: returns the old
  /// JSON list, or null if there is none.
  final Future<String?> Function()? readLegacy;
  final Future<void> Function()? clearLegacy;

  /// What was last written, so unchanged visits are not written again.
  final Map<String, Map<String, dynamic>> _written = {};

  @override
  Future<List<Visit>> loadAll() async {
    if (_box.isEmpty) await _migrateLegacy();
    _written.clear();
    final visits = <Visit>[];
    for (final key in _box.keys) {
      final json = Map<String, dynamic>.from(_box.get(key)!);
      _written[key as String] = json;
      visits.add(Visit.fromJson(json));
    }
    return visits;
  }

  @override
  Future<void> saveAll(List<Visit> visits) async {
    final changed = <String, Map<String, dynamic>>{};
    for (final v in visits) {
      final json = v.toJson();
      if (!_sameJson(_written[v.id], json)) changed[v.id] = json;
    }
    final ids = {for (final v in visits) v.id};
    final gone = _box.keys.where((k) => !ids.contains(k)).toList();

    if (changed.isNotEmpty) await _box.putAll(changed);
    if (gone.isNotEmpty) await _box.deleteAll(gone);
    _written
      ..addAll(changed)
      ..removeWhere((id, _) => !ids.contains(id));
  }

  Future<void> _migrateLegacy() async {
    final raw = await readLegacy?.call();
    if (raw == null) return;
    final list = (jsonDecode(raw) as List<dynamic>)
        .cast<Map<String, dynamic>>();
    await _box.putAll({for (final json in list) json['id'] as String: json});
    await clearLegacy?.call();
  }

  static bool _sameJson(Map<String, dynamic>? a, Map<String, dynamic> b) =>
      a != null && jsonEncode(a) == jsonEncode(b);
}

/// In-memory store, used by tests. Survives "restarts" as long as the same
/// instance is passed to a new repository.
class InMemoryVisitLocalProvider implements VisitLocalProvider {
  List<Map<String, dynamic>> _rows = [];
  int saveCount = 0;

  @override
  Future<List<Visit>> loadAll() async => _rows.map(Visit.fromJson).toList();

  @override
  Future<void> saveAll(List<Visit> visits) async {
    saveCount++;
    _rows = visits.map((v) => v.toJson()).toList();
  }
}

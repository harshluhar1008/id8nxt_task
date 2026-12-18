import 'dart:async';

import 'package:equatable/equatable.dart';

import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_local_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_remote_provider.dart';

/// What the repository currently knows. Emitted on [VisitRepository.snapshots].
class RepoSnapshot extends Equatable {
  const RepoSnapshot({
    required this.visits,
    required this.isSyncing,
    this.lastSyncedAt,
  });

  /// All visits, newest first.
  final List<Visit> visits;
  final bool isSyncing;

  /// When the server last accepted a visit in this session, if ever.
  final DateTime? lastSyncedAt;

  @override
  List<Object?> get props => [visits, isSyncing, lastSyncedAt];
}

/// Single source of truth for visits, and the sync engine.
///
/// Rules it keeps:
/// 1. A visit is written to the phone *before* anything touches the network.
/// 2. Every status change is written back, so a restart never loses state.
/// 3. A new visit is sent once, right after it is saved. If that fails, it
///    is **not** retried automatically: it waits until the agent taps Sync
///    ([syncPending]).
/// 4. Only one sync round runs at a time, so a visit is never sent twice in
///    parallel (and the server deduplicates by id for the rest).
class VisitRepository {
  VisitRepository({
    required this._local,
    required this._remote,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final VisitLocalProvider _local;
  final VisitRemoteProvider _remote;
  final DateTime Function() _clock;

  final _controller = StreamController<RepoSnapshot>.broadcast();
  List<Visit> _visits = [];
  bool _syncing = false;
  DateTime? _lastSyncedAt;
  bool _disposed = false;

  /// Work asked for while a round was running: "send everything" (Sync
  /// button) and/or specific new visits. The running round picks it up.
  bool _requestedAll = false;
  final Set<String> _requestedIds = {};

  /// Disk writes run one after another, each saving the latest list, so a
  /// slow write can never overwrite a newer one.
  Future<void> _writeChain = Future.value();

  /// Visits added in memory whose first save hasn't finished yet. They are
  /// not uploaded until they are safely on disk.
  final Set<String> _notYetDurable = {};

  DateTime now() => _clock();

  RepoSnapshot get current => RepoSnapshot(
    visits: List.unmodifiable(_visits),
    isSyncing: _syncing,
    lastSyncedAt: _lastSyncedAt,
  );

  /// Emits a new snapshot on every change.
  Stream<RepoSnapshot> get snapshots => _controller.stream;

  /// Loads visits from the phone. Leftover unsynced visits are **not** sent;
  /// they wait for the Sync button. Throws if local storage can't be read.
  Future<void> load() async {
    final loaded = await _local.loadAll();
    // A visit stuck in "syncing" means the app died mid-request. We don't
    // know if it arrived, so it goes back to waiting; the server dedupes by
    // id if the agent syncs it again.
    _visits =
        loaded
            .map(
              (v) => v.status == SyncStatus.syncing
                  ? v.copyWith(status: SyncStatus.pending)
                  : v,
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _emit();
  }

  /// Saves a new visit on the phone, then sends that one visit once.
  ///
  /// Throws if the visit could not be saved locally, so the form can keep the
  /// agent's input instead of pretending it worked.
  Future<Visit> addVisit({
    required String shopName,
    required VisitOutcome outcome,
    required String note,
    String? photoPath,
    DateTime? visitedAt,
    GeoPoint? location,
  }) async {
    final visit = Visit.create(
      shopName: shopName.trim(),
      outcome: outcome,
      note: note.trim(),
      // When the agent was at the shop; defaults to now. Never in the future.
      now: visitedAt == null || visitedAt.isAfter(_clock())
          ? _clock()
          : visitedAt,
      photoPath: photoPath,
      location: location,
    );
    _visits = [visit, ..._visits];
    _notYetDurable.add(visit.id);
    try {
      await _persist(); // durable first
    } catch (_) {
      _visits = _visits.where((v) => v.id != visit.id).toList();
      _emit();
      rethrow;
    } finally {
      _notYetDurable.remove(visit.id);
    }
    _emit();
    unawaited(_sync(onlyId: visit.id));
    return visit;
  }

  /// The Sync button: sends every unsynced visit once. Nothing is scheduled
  /// afterwards; whatever still fails waits for the next tap.
  Future<void> syncPending() => _sync();

  /// The Retry button on one failed visit: sends just that visit, once.
  Future<void> syncOne(String visitId) => _sync(onlyId: visitId);

  Future<void> _sync({String? onlyId}) async {
    if (_disposed) return;
    if (onlyId == null) {
      _requestedAll = true;
    } else {
      _requestedIds.add(onlyId);
    }
    // A round is already running; it picks up this request when it finishes.
    if (_syncing) return;

    _syncing = true;
    _emit();
    try {
      while ((_requestedAll || _requestedIds.isNotEmpty) && !_disposed) {
        final all = _requestedAll;
        final ids = {..._requestedIds};
        _requestedAll = false;
        _requestedIds.clear();

        final toSend = _visits
            .where(
              (v) =>
                  !v.isSynced &&
                  !_notYetDurable.contains(v.id) &&
                  (all || ids.contains(v.id)),
            )
            .toList();
        for (final visit in toSend) {
          if (_disposed) return;
          await _upload(visit);
        }
      }
    } finally {
      _syncing = false;
    }
    _emit();
  }

  Future<void> _upload(Visit visit) async {
    await _setVisit(visit.id, (v) => v.copyWith(status: SyncStatus.syncing));
    try {
      await _remote.upload(visit);
      _lastSyncedAt = _clock();
      await _setVisit(
        visit.id,
        (v) => v.copyWith(status: SyncStatus.synced, clearError: true),
      );
    } catch (e) {
      await _setVisit(
        visit.id,
        (v) => v.copyWith(
          status: SyncStatus.failed,
          attempts: v.attempts + 1,
          lastError: e.toString(),
        ),
      );
    }
  }

  Future<void> _setVisit(String id, Visit Function(Visit) change) async {
    final index = _visits.indexWhere((v) => v.id == id);
    if (index == -1) return;
    final updated = [..._visits];
    updated[index] = change(updated[index]);
    _visits = updated;
    _emit();
    try {
      await _persist();
    } catch (_) {
      // In-memory state is still right and the next write persists it.
      // Losing a status update is safe: unsynced visits are simply re-sent
      // and the server dedupes by id.
    }
  }

  /// Queues a write of the current list after any write already running.
  Future<void> _persist() {
    final result = _writeChain.then((_) => _local.saveAll(_visits));
    _writeChain = result.catchError((_) {}); // keep the chain alive
    return result;
  }

  void _emit() {
    if (!_disposed) _controller.add(current);
  }

  Future<void> dispose() async {
    _disposed = true;
    await _controller.close();
  }
}

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:id8nxt_task/core/utils/date_format.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_remote_provider.dart';
import 'package:id8nxt_task/features/visits/data/repositories/visit_repository.dart';

part 'visits_event.dart';
part 'visits_state.dart';

/// Drives the "Today's visits" page. The repository does the saving and
/// syncing; this bloc turns its snapshots into screen state.
class VisitsBloc extends Bloc<VisitsEvent, VisitsState> {
  VisitsBloc({required this._repository, FakeVisitRemoteProvider? simulator})
    : _simulator = simulator,
      super(VisitsState(online: simulator?.online ?? true)) {
    on<VisitsStarted>(_onStarted);
    on<VisitsSyncRequested>(_onSyncRequested);
    on<VisitsNetworkToggled>(_onNetworkToggled);
    on<VisitRetryRequested>(_onRetryRequested);
    on<VisitsDayShifted>(_onDayShifted);
    on<VisitsTimeFilterSet>((event, emit) {
      final from = event.fromMinute, to = event.toMinute;
      emit(
        state.copyWith(
          timeRange: () => from == null || to == null
              ? null
              : (from <= to ? (from, to) : (to, from)),
        ),
      );
    });
    on<VisitsDaySelected>((event, emit) {
      final today = dateOnly(_repository.now());
      final day = dateOnly(event.day);
      emit(
        state.copyWith(
          today: today,
          selectedDay: () => day.isBefore(today) ? day : null,
        ),
      );
    });
  }

  final VisitRepository _repository;
  final FakeVisitRemoteProvider? _simulator;
  bool _listening = false;

  Future<void> _onStarted(
    VisitsStarted event,
    Emitter<VisitsState> emit,
  ) async {
    if (_listening) return;
    emit(state.copyWith(status: VisitsStatus.loading, error: () => null));
    try {
      await _repository.load();
    } catch (e) {
      emit(
        state.copyWith(
          status: VisitsStatus.failure,
          error: () => 'Could not read saved visits: $e',
        ),
      );
      return;
    }
    _listening = true;
    emit(_fromSnapshot(_repository.current));
    await emit.forEach<RepoSnapshot>(
      _repository.snapshots,
      onData: _fromSnapshot,
    );
  }

  Future<void> _onSyncRequested(
    VisitsSyncRequested event,
    Emitter<VisitsState> emit,
  ) async {
    if (state.status != VisitsStatus.ready) return;
    await _repository.syncPending();
  }

  Future<void> _onRetryRequested(
    VisitRetryRequested event,
    Emitter<VisitsState> emit,
  ) async {
    if (state.status != VisitsStatus.ready) return;
    await _repository.syncOne(event.visitId);
  }

  void _onDayShifted(VisitsDayShifted event, Emitter<VisitsState> emit) {
    final today = dateOnly(_repository.now());
    final shown = dateOnly(state.shownDay);
    var next = DateTime(shown.year, shown.month, shown.day + event.days);
    if (next.isAfter(today)) next = today;
    emit(
      state.copyWith(
        today: today,
        selectedDay: () => isSameDay(next, today) ? null : next,
      ),
    );
  }

  void _onNetworkToggled(
    VisitsNetworkToggled event,
    Emitter<VisitsState> emit,
  ) {
    final simulator = _simulator;
    if (simulator == null) return;
    simulator.online = event.online;
    // No automatic sync when signal returns: the agent taps Sync.
    emit(state.copyWith(online: event.online));
  }

  VisitsState _fromSnapshot(RepoSnapshot s) {
    return state.copyWith(
      status: VisitsStatus.ready,
      visits: s.visits,
      today: dateOnly(_repository.now()),
      isSyncing: s.isSyncing,
      lastSyncedAt: () => s.lastSyncedAt,
    );
  }
}

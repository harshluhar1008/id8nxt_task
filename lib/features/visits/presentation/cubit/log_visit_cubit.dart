import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/data/repositories/visit_repository.dart';

part 'log_visit_state.dart';

/// Saves one visit from the form. Success means "safely on the phone";
/// syncing to the server happens in the background afterwards.
class LogVisitCubit extends Cubit<LogVisitState> {
  LogVisitCubit(this._repository) : super(const LogVisitState());

  final VisitRepository _repository;

  Future<void> submit({
    required String shopName,
    required VisitOutcome outcome,
    required String note,
    String? photoPath,
    DateTime? visitedAt,
    GeoPoint? location,
  }) async {
    if (state.status == LogVisitStatus.submitting) return; // no double taps
    emit(const LogVisitState(status: LogVisitStatus.submitting));
    try {
      await _repository.addVisit(
        shopName: shopName,
        outcome: outcome,
        note: note,
        photoPath: photoPath,
        visitedAt: visitedAt,
        location: location,
      );
      emit(const LogVisitState(status: LogVisitStatus.success));
    } catch (e) {
      emit(
        LogVisitState(
          status: LogVisitStatus.failure,
          error: 'Could not save the visit on this phone. Please try again.',
        ),
      );
    }
  }
}

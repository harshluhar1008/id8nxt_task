part of 'visits_bloc.dart';

sealed class VisitsEvent extends Equatable {
  const VisitsEvent();

  @override
  List<Object?> get props => [];
}

/// Load from the phone and start listening. Also used for "Try again".
final class VisitsStarted extends VisitsEvent {
  const VisitsStarted();
}

/// Agent tapped Sync (or pulled to refresh). The only way unsynced visits
/// are sent again.
final class VisitsSyncRequested extends VisitsEvent {
  const VisitsSyncRequested();
}

/// Demo only: flip the fake network on or off.
final class VisitsNetworkToggled extends VisitsEvent {
  const VisitsNetworkToggled(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}

/// Retry button on one failed visit.
final class VisitRetryRequested extends VisitsEvent {
  const VisitRetryRequested(this.visitId);

  final String visitId;

  @override
  List<Object?> get props => [visitId];
}

/// Date arrows on the visits list: -1 = the day before, +1 = the day after.
/// Never goes past today.
final class VisitsDayShifted extends VisitsEvent {
  const VisitsDayShifted(this.days);

  final int days;

  @override
  List<Object?> get props => [days];
}

/// Show a given day, e.g. the day of a visit that was just logged.
final class VisitsDaySelected extends VisitsEvent {
  const VisitsDaySelected(this.day);

  final DateTime day;

  @override
  List<Object?> get props => [day];
}

/// Time filter on the visits list: show only visits between [fromMinute]
/// and [toMinute] (minutes after midnight). Both null clears the filter.
/// If the times are given the wrong way round, they are swapped.
final class VisitsTimeFilterSet extends VisitsEvent {
  const VisitsTimeFilterSet({this.fromMinute, this.toMinute});

  const VisitsTimeFilterSet.clear() : fromMinute = null, toMinute = null;

  final int? fromMinute;
  final int? toMinute;

  @override
  List<Object?> get props => [fromMinute, toMinute];
}

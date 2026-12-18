part of 'visits_bloc.dart';

enum VisitsStatus { loading, ready, failure }

final class VisitsState extends Equatable {
  const VisitsState({
    this.status = VisitsStatus.loading,
    this.visits = const [],
    this.today,
    this.selectedDay,
    this.fromMinute,
    this.toMinute,
    this.isSyncing = false,
    this.lastSyncedAt,
    this.online = true,
    this.error,
  });

  final VisitsStatus status;

  /// Every visit on the phone, all days, newest first.
  final List<Visit> visits;

  /// Today's date, from the repository clock (null until loaded).
  final DateTime? today;

  /// The day the list shows. Null means today.
  final DateTime? selectedDay;

  /// Time filter, as minutes after midnight (inclusive). Null = no filter.
  /// Kept when the shown day changes.
  final int? fromMinute;
  final int? toMinute;

  bool get hasTimeFilter => fromMinute != null && toMinute != null;

  final bool isSyncing;

  /// When the server last accepted a visit in this session.
  final DateTime? lastSyncedAt;

  /// Demo network switch state.
  final bool online;
  final String? error;

  DateTime get shownDay => selectedDay ?? today ?? dateOnly(DateTime.now());

  bool get showingToday => today == null || isSameDay(shownDay, today!);

  /// Visits on [shownDay] (and in the time filter, if set), newest first.
  List<Visit> get dayVisits => visits.where((v) {
    if (!isSameDay(v.createdAt, shownDay)) return false;
    if (!hasTimeFilter) return true;
    final m = v.createdAt.hour * 60 + v.createdAt.minute;
    return m >= fromMinute! && m <= toMinute!;
  }).toList();

  /// Every visit not yet on the server, across all days, newest first.
  /// Not only the shown day: nothing unsynced is hidden.
  List<Visit> get unsyncedVisits => visits.where((v) => !v.isSynced).toList();

  /// Waiting or being sent right now.
  List<Visit> get pendingVisits => visits
      .where((v) => !v.isSynced && v.status != SyncStatus.failed)
      .toList();

  /// Last attempt failed; waiting for Retry / Sync now.
  List<Visit> get failedVisits =>
      visits.where((v) => v.status == SyncStatus.failed).toList();

  int get unsyncedCount => visits.where((v) => !v.isSynced).length;

  VisitsState copyWith({
    VisitsStatus? status,
    List<Visit>? visits,
    DateTime? today,
    DateTime? Function()? selectedDay,
    (int, int)? Function()? timeRange,
    bool? isSyncing,
    DateTime? Function()? lastSyncedAt,
    bool? online,
    String? Function()? error,
  }) {
    return VisitsState(
      status: status ?? this.status,
      visits: visits ?? this.visits,
      today: today ?? this.today,
      selectedDay: selectedDay != null ? selectedDay() : this.selectedDay,
      fromMinute: timeRange != null ? timeRange()?.$1 : fromMinute,
      toMinute: timeRange != null ? timeRange()?.$2 : toMinute,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt != null ? lastSyncedAt() : this.lastSyncedAt,
      online: online ?? this.online,
      error: error != null ? error() : this.error,
    );
  }

  @override
  List<Object?> get props => [
    status,
    visits,
    today,
    selectedDay,
    fromMinute,
    toMinute,
    isSyncing,
    lastSyncedAt,
    online,
    error,
  ];
}

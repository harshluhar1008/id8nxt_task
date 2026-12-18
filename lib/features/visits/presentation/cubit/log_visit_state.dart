part of 'log_visit_cubit.dart';

enum LogVisitStatus { idle, submitting, success, failure }

final class LogVisitState extends Equatable {
  const LogVisitState({this.status = LogVisitStatus.idle, this.error});

  final LogVisitStatus status;
  final String? error;

  @override
  List<Object?> get props => [status, error];
}

import 'dart:math';

import 'package:id8nxt_task/core/errors/exceptions.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';

/// The server the visits are sent to.
abstract class VisitRemoteProvider {
  /// Sends one visit. Completes when the server has stored it, throws
  /// [SyncException] otherwise. Must be idempotent on [Visit.id].
  Future<void> upload(Visit visit);
}

/// A local stand-in for the real backend.
///
/// - [online] = false simulates no signal: every call fails.
/// - [failureRate] makes some calls fail even when "online", like a flaky
///   field connection.
/// - The "server" deduplicates by visit id, so a retry after a lost response
///   never creates a second record.
class FakeVisitRemoteProvider implements VisitRemoteProvider {
  FakeVisitRemoteProvider({
    this.online = true,
    this.failureRate = 0.25,
    this.latency = const Duration(milliseconds: 700),
    Random? random,
  }) : _random = random ?? Random();

  bool online;
  double failureRate;
  final Duration latency;
  final Random _random;

  /// What the "server" has received, keyed by visit id.
  final Map<String, Visit> received = {};

  @override
  Future<void> upload(Visit visit) async {
    await Future<void>.delayed(latency);
    if (!online) {
      throw SyncException('No connection');
    }
    if (_random.nextDouble() < failureRate) {
      throw SyncException('Server timed out');
    }
    received[visit.id] = visit;
  }
}

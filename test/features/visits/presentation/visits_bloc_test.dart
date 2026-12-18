import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:id8nxt_task/features/visits/presentation/cubit/log_visit_cubit.dart';
import 'package:id8nxt_task/features/visits/presentation/bloc/visits_bloc.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_local_provider.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_remote_provider.dart';
import 'package:id8nxt_task/features/visits/data/repositories/visit_repository.dart';

import '../../../helpers/test_doubles.dart';

void main() {
  group('VisitsBloc', () {
    blocTest<VisitsBloc, VisitsState>(
      'shows an error state when saved visits cannot be read',
      build: () => VisitsBloc(
        repository: VisitRepository(
          local: BrokenStore()..failReads = true,
          remote: ScriptedApi(),
        ),
      ),
      act: (b) => b.add(const VisitsStarted()),
      expect: () => [
        isA<VisitsState>().having(
          (s) => s.status,
          'status',
          VisitsStatus.loading,
        ),
        isA<VisitsState>()
            .having((s) => s.status, 'status', VisitsStatus.failure)
            .having((s) => s.error, 'error', contains('disk unreadable')),
      ],
    );

    blocTest<VisitsBloc, VisitsState>(
      'starts empty and ready when nothing is saved',
      build: () => VisitsBloc(
        repository: VisitRepository(
          local: InMemoryVisitLocalProvider(),
          remote: ScriptedApi(),
        ),
      ),
      act: (b) => b.add(const VisitsStarted()),
      wait: const Duration(milliseconds: 10),
      verify: (b) {
        expect(b.state.status, VisitsStatus.ready);
        expect(b.state.dayVisits, isEmpty);
        expect(b.state.unsyncedCount, 0);
      },
    );

    test('a queued visit is delivered only when Sync is tapped', () async {
      final api = FakeVisitRemoteProvider(
        failureRate: 0,
        latency: Duration.zero,
      );
      final repo = VisitRepository(
        local: InMemoryVisitLocalProvider(),
        remote: api,
      );
      final bloc = VisitsBloc(repository: repo, simulator: api)
        ..add(const VisitsStarted());
      await Future<void>.delayed(Duration.zero);

      bloc.add(const VisitsNetworkToggled(false));
      await Future<void>.delayed(Duration.zero);
      await repo.addVisit(
        shopName: 'Patel Kirana',
        outcome: VisitOutcome.followUp,
        note: '',
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state.online, isFalse);
      expect(bloc.state.unsyncedCount, 1);
      expect(api.received, isEmpty);

      // Signal back: nothing is sent until the agent taps Sync.
      bloc.add(const VisitsNetworkToggled(true));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state.unsyncedCount, 1);
      expect(api.received, isEmpty);

      bloc.add(const VisitsSyncRequested());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state.unsyncedCount, 0);
      expect(api.received, hasLength(1));

      await bloc.close();
      await repo.dispose();
    });
  });

  group('LogVisitCubit', () {
    blocTest<LogVisitCubit, LogVisitState>(
      'submitting -> success when the visit is saved',
      build: () => LogVisitCubit(
        VisitRepository(
          local: InMemoryVisitLocalProvider(),
          remote: ScriptedApi(),
        ),
      ),
      act: (c) =>
          c.submit(shopName: 'A', outcome: VisitOutcome.orderPlaced, note: ''),
      expect: () => const [
        LogVisitState(status: LogVisitStatus.submitting),
        LogVisitState(status: LogVisitStatus.success),
      ],
    );

    blocTest<LogVisitCubit, LogVisitState>(
      'submitting -> failure when the phone cannot save',
      build: () => LogVisitCubit(
        VisitRepository(local: BrokenStore(), remote: ScriptedApi()),
      ),
      act: (c) =>
          c.submit(shopName: 'A', outcome: VisitOutcome.orderPlaced, note: ''),
      expect: () => [
        const LogVisitState(status: LogVisitStatus.submitting),
        isA<LogVisitState>().having(
          (s) => s.status,
          'status',
          LogVisitStatus.failure,
        ),
      ],
    );
  });
}

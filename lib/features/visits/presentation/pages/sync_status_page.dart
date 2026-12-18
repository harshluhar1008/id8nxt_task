import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:id8nxt_task/core/theme/app_theme.dart';
import 'package:id8nxt_task/core/utils/date_format.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/presentation/bloc/visits_bloc.dart';
import 'package:id8nxt_task/features/visits/presentation/widgets/network_toggle.dart';
import 'package:id8nxt_task/features/visits/presentation/widgets/sync_status_badge.dart';

/// Screen 3: offline sync status. Signal, a Sync now button, the visits
/// waiting to upload and the ones that failed (each with its own Retry).
/// Nothing is retried automatically.
class SyncStatusPage extends StatelessWidget {
  const SyncStatusPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync Status'),
        centerTitle: false,
        titleTextStyle: const TextStyle(
          color: Colors.black87,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
        actions: const [NetworkToggle()],
      ),
      body: BlocBuilder<VisitsBloc, VisitsState>(
        builder: (context, state) {
          final pending = state.pendingVisits;
          final failed = state.failedVisits;
          final now = DateTime.now();
          return RefreshIndicator(
            onRefresh: () async =>
                context.read<VisitsBloc>().add(const VisitsSyncRequested()),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _StatusCard(state: state),
                if (pending.isEmpty && failed.isEmpty) ...[
                  const SizedBox(height: 24),
                  const _AllSynced(),
                ],
                if (pending.isNotEmpty) ...[
                  _SectionTitle('Pending uploads (${pending.length})'),
                  for (final v in pending) ...[
                    _PendingTile(visit: v, now: now),
                    const SizedBox(height: 8),
                  ],
                ],
                if (failed.isNotEmpty) ...[
                  _SectionTitle('Failed uploads (${failed.length})'),
                  for (final v in failed) ...[
                    _FailedTile(visit: v, now: now, busy: state.isSyncing),
                    const SizedBox(height: 8),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});

  final VisitsState state;

  @override
  Widget build(BuildContext context) {
    final (String title, Color dot) = state.isSyncing
        ? ('Syncing…', AppTheme.primary)
        : state.online
        ? ('Online', AppTheme.syncedColor)
        : ('Offline', AppTheme.pendingColor);
    final unsynced = state.unsyncedCount;
    final String message;
    if (unsynced == 0) {
      message = 'All visits are on the server.';
    } else if (!state.online) {
      message =
          'Visits are saved on this phone. Tap Sync now when you are '
          'back online.';
    } else {
      message =
          '$unsynced visit(s) not on the server yet. Tap Sync now to '
          'send them.';
    }
    final last = state.lastSyncedAt;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    key: const Key('network-status'),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('sync-now-button'),
                  onPressed: state.isSyncing || unsynced == 0
                      ? null
                      : () => context.read<VisitsBloc>().add(
                          const VisitsSyncRequested(),
                        ),
                  icon: const Icon(Icons.sync, size: 18),
                  label: const Text('Sync now'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1F8A8A),
                    side: const BorderSide(color: Color(0xFF9FD3D3)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              last == null
                  ? 'Last synced: not yet'
                  : 'Last synced: ${formatTime(last)}',
              key: const Key('last-synced'),
              style: const TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          fontSize: 14,
        ),
      ),
    );
  }
}

class _PendingTile extends StatelessWidget {
  const _PendingTile({required this.visit, required this.now});

  final Visit visit;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final state = visit.status == SyncStatus.syncing ? 'uploading…' : 'queued';
    return Card(
      child: ListTile(
        leading: SyncStatusBadge(visit: visit, size: 24),
        title: Text(
          visit.shopName,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          '${visit.outcome.label} · ${formatAgo(visit.createdAt, now)} · '
          '$state',
          style: const TextStyle(color: AppTheme.muted, fontSize: 13),
        ),
      ),
    );
  }
}

class _FailedTile extends StatelessWidget {
  const _FailedTile({
    required this.visit,
    required this.now,
    required this.busy,
  });

  final Visit visit;
  final DateTime now;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final tries =
        '${visit.attempts} '
        '${visit.attempts == 1 ? 'attempt' : 'attempts'}';
    return Card(
      color: AppTheme.failedBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.failedBorder),
      ),
      child: ListTile(
        leading: SyncStatusBadge(visit: visit, size: 24),
        title: Text(
          visit.shopName,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          '${visit.lastError ?? 'Upload failed'} · $tries\n'
          '${visit.outcome.label} · ${formatAgo(visit.createdAt, now)}',
          style: const TextStyle(color: AppTheme.failedColor, fontSize: 13),
        ),
        isThreeLine: true,
        trailing: OutlinedButton.icon(
          key: Key('retry-${visit.id}'),
          onPressed: busy
              ? null
              : () => context.read<VisitsBloc>().add(
                  VisitRetryRequested(visit.id),
                ),
          icon: const Icon(Icons.sync, size: 16),
          label: const Text('Retry'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF1F8A8A),
            side: const BorderSide(color: Color(0xFF9FD3D3)),
            visualDensity: VisualDensity.compact,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ),
    );
  }
}

class _AllSynced extends StatelessWidget {
  const _AllSynced();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        Icon(Icons.cloud_done_outlined, size: 56, color: AppTheme.syncedColor),
        SizedBox(height: 10),
        Text('Nothing waiting', style: TextStyle(fontSize: 16)),
        SizedBox(height: 4),
        Text(
          'Every visit is safe on the server.',
          style: TextStyle(color: AppTheme.muted),
        ),
      ],
    );
  }
}

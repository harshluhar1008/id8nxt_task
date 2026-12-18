import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:id8nxt_task/core/theme/app_theme.dart';
import 'package:id8nxt_task/features/visits/presentation/bloc/visits_bloc.dart';

/// Shown above the list only while something is not on the server yet.
/// Carries the Sync button; nothing is retried automatically.
class SyncBanner extends StatelessWidget {
  const SyncBanner({super.key, required this.state});

  final VisitsState state;

  @override
  Widget build(BuildContext context) {
    if (!state.isSyncing && state.unsyncedCount == 0) {
      return const SizedBox.shrink();
    }
    final text = state.isSyncing
        ? 'Syncing ${state.unsyncedCount} visit(s)…'
        : '${state.unsyncedCount} saved on phone, not synced yet';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8E6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFF2DDA4)),
        ),
        child: Row(
          children: [
            Icon(
              state.isSyncing ? Icons.sync : Icons.cloud_off,
              size: 18,
              color: AppTheme.pendingColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                key: const Key('sync-banner'),
                style: const TextStyle(fontSize: 13),
              ),
            ),
            if (state.isSyncing)
              const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              TextButton.icon(
                key: const Key('banner-sync-button'),
                onPressed: () =>
                    context.read<VisitsBloc>().add(const VisitsSyncRequested()),
                icon: const Icon(Icons.sync, size: 18),
                label: const Text('Sync'),
              ),
          ],
        ),
      ),
    );
  }
}

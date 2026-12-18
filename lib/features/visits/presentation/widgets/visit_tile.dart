import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'package:id8nxt_task/core/theme/app_theme.dart';
import 'package:id8nxt_task/core/utils/date_format.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/features/visits/presentation/widgets/sync_status_badge.dart';

/// One visit card: time, shop, outcome, note, and a sync status icon.
class VisitTile extends StatelessWidget {
  const VisitTile({super.key, required this.visit});

  final Visit visit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.schedule, size: 18, color: AppTheme.primary),
                const SizedBox(width: 6),
                Text(
                  formatTime(visit.createdAt),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const Spacer(),
                SyncStatusBadge(visit: visit),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        visit.shopName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _OutcomeChip(outcome: visit.outcome),
                      if (visit.location != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: AppTheme.muted,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                visit.location!.label,
                                key: const Key('visit-location'),
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppTheme.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (visit.note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          visit.note,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (visit.photoPath != null) ...[
                  const SizedBox(width: 10),
                  _Thumbnail(path: visit.photoPath!),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OutcomeChip extends StatelessWidget {
  const _OutcomeChip({required this.outcome});

  final VisitOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final color = switch (outcome) {
      VisitOutcome.orderPlaced => AppTheme.syncedColor,
      VisitOutcome.followUp => AppTheme.primary,
      VisitOutcome.noOrder => AppTheme.muted,
      VisitOutcome.shopClosed => AppTheme.failedColor,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        outcome.label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Small shop-front photo on the card. Shows an icon if the file is gone.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.file(
        File(path),
        key: const Key('visit-photo'),
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        cacheWidth: 192,
        errorBuilder: (_, _, _) => Container(
          width: 64,
          height: 64,
          color: const Color(0xFFE9ECF0),
          child: const Icon(Icons.storefront, color: AppTheme.muted),
        ),
      ),
    );
  }
}

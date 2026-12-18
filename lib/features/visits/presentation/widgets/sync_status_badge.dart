import 'package:material_ui/material_ui.dart';

import 'package:id8nxt_task/core/theme/app_theme.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';

/// Per-visit sync state as one icon. The tooltip (and screen-reader label)
/// says it in words, with the last error when there is one.
class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({super.key, required this.visit, this.size = 20});

  final Visit visit;
  final double size;

  static String labelFor(SyncStatus status) => switch (status) {
    SyncStatus.synced => 'Synced',
    SyncStatus.syncing => 'Uploading',
    SyncStatus.pending => 'Waiting',
    SyncStatus.failed => 'Not synced',
  };

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color) = switch (visit.status) {
      SyncStatus.synced => (Icons.check_circle, AppTheme.syncedColor),
      SyncStatus.syncing => (Icons.cloud_upload_outlined, AppTheme.primary),
      SyncStatus.pending => (Icons.schedule, AppTheme.pendingColor),
      SyncStatus.failed => (Icons.error_outline, AppTheme.failedColor),
    };
    final label = labelFor(visit.status);
    return Tooltip(
      message: visit.lastError == null
          ? label
          : '$label (${visit.attempts} tries): ${visit.lastError}',
      child: Icon(icon, color: color, size: size, semanticLabel: label),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:id8nxt_task/core/theme/app_theme.dart';
import 'package:id8nxt_task/core/utils/date_format.dart';
import 'package:id8nxt_task/core/widgets/empty_view.dart';
import 'package:id8nxt_task/core/widgets/error_view.dart';
import 'package:id8nxt_task/core/widgets/loading_view.dart';
import 'package:id8nxt_task/features/visits/data/repositories/visit_repository.dart';
import 'package:id8nxt_task/features/visits/presentation/bloc/visits_bloc.dart';
import 'package:id8nxt_task/features/visits/presentation/cubit/log_visit_cubit.dart';
import 'package:id8nxt_task/features/visits/presentation/pages/log_visit_page.dart';
import 'package:id8nxt_task/features/visits/presentation/pages/sync_status_page.dart';
import 'package:id8nxt_task/features/visits/presentation/widgets/network_toggle.dart';
import 'package:id8nxt_task/features/visits/presentation/widgets/sync_banner.dart';
import 'package:id8nxt_task/features/visits/presentation/widgets/visit_tile.dart';

/// Screen 1: the visits of one day (today by default) and their sync state.
class VisitsPage extends StatelessWidget {
  const VisitsPage({super.key});

  Future<void> _openForm(BuildContext context) async {
    final repository = context.read<VisitRepository>();
    // The last "saved" message must not cover the new form's buttons.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final savedAt = await Navigator.of(context).push<DateTime>(
      MaterialPageRoute(
        builder: (_) => BlocProvider(
          create: (_) => LogVisitCubit(repository),
          child: const LogVisitPage(),
        ),
      ),
    );
    if (savedAt != null && context.mounted) {
      // Show the day the visit belongs to, so the agent sees it in the list.
      context.read<VisitsBloc>().add(VisitsDaySelected(savedAt));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Visit saved on this phone')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Visits'),
        leading: const NetworkToggle(),
        actions: const [_SyncStatusButton(), SizedBox(width: 4)],
      ),
      body: BlocBuilder<VisitsBloc, VisitsState>(
        builder: (context, state) => switch (state.status) {
          VisitsStatus.loading => const LoadingView(),
          VisitsStatus.failure => ErrorView(
            message: state.error ?? 'Something went wrong',
            onRetry: () =>
                context.read<VisitsBloc>().add(const VisitsStarted()),
          ),
          VisitsStatus.ready => _VisitsBody(state: state),
        },
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add-visit-button'),
        tooltip: 'Log visit',
        onPressed: () => _openForm(context),
        child: const Icon(Icons.add, size: 30),
      ),
    );
  }
}

class _VisitsBody extends StatelessWidget {
  const _VisitsBody({required this.state});

  final VisitsState state;

  @override
  Widget build(BuildContext context) {
    final visits = state.dayVisits;
    return Column(
      children: [
        _DayBar(state: state),
        _FilterBar(state: state),
        SyncBanner(state: state),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async =>
                context.read<VisitsBloc>().add(const VisitsSyncRequested()),
            child: visits.isEmpty
                ? EmptyView(
                    icon: Icons.storefront,
                    title: state.hasTimeFilter
                        ? 'No visits in this time range'
                        : state.showingToday
                        ? 'No visits logged today'
                        : 'No visits on this day',
                    subtitle: state.hasTimeFilter
                        ? 'Change or clear the time above.'
                        : state.showingToday
                        ? 'Tap + after each shop. It works without signal.'
                        : null,
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                    itemCount: visits.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => VisitTile(visit: visits[i]),
                  ),
          ),
        ),
      ],
    );
  }
}

/// "‹  Yesterday / 13 Oct 2025  ›"
class _DayBar extends StatelessWidget {
  const _DayBar({required this.state});

  final VisitsState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<VisitsBloc>();
    final day = state.shownDay;
    final today = state.today ?? day;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Row(
        children: [
          _RoundArrow(
            key: const Key('previous-day'),
            icon: Icons.chevron_left,
            tooltip: 'Previous day',
            onPressed: () => bloc.add(const VisitsDayShifted(-1)),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  dayLabel(day, today),
                  key: const Key('day-label'),
                  style: const TextStyle(fontSize: 15),
                ),
                Text(
                  formatDate(day),
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          _RoundArrow(
            key: const Key('next-day'),
            icon: Icons.chevron_right,
            tooltip: 'Next day',
            onPressed: state.showingToday
                ? null
                : () => bloc.add(const VisitsDayShifted(1)),
          ),
        ],
      ),
    );
  }
}

/// Two buttons under the day bar: [Date] picks the day, [Time] picks a
/// From–To range (with ✕ to clear it).
class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.state});

  final VisitsState state;

  static String _label(int minute) =>
      formatTime(DateTime(2000, 1, 1, minute ~/ 60, minute % 60));

  static TimeOfDay _time(int minute) =>
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60);

  Future<void> _pickDate(BuildContext context) async {
    final bloc = context.read<VisitsBloc>();
    final today = state.today ?? dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: state.shownDay,
      firstDate: DateTime(today.year - 1, today.month, today.day),
      lastDate: today,
      helpText: 'Show visits on',
    );
    if (picked != null) bloc.add(VisitsDaySelected(picked));
  }

  Future<void> _pickTime(BuildContext context) async {
    final bloc = context.read<VisitsBloc>();
    final from = await showTimePicker(
      context: context,
      initialTime: _time(state.fromMinute ?? 9 * 60),
      helpText: 'From',
    );
    if (from == null || !context.mounted) return;
    final to = await showTimePicker(
      context: context,
      initialTime: _time(state.toMinute ?? 18 * 60),
      helpText: 'To',
    );
    if (to == null) return;
    bloc.add(
      VisitsTimeFilterSet(
        fromMinute: from.hour * 60 + from.minute,
        toMinute: to.hour * 60 + to.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = state.hasTimeFilter;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: _FilterButton(
              key: const Key('pick-day'),
              icon: Icons.calendar_month_outlined,
              label: 'Date',
              value: formatDate(state.shownDay),
              onPressed: () => _pickDate(context),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _FilterButton(
              key: const Key('time-filter'),
              icon: Icons.schedule,
              label: 'Time',
              value: active
                  ? '${_label(state.fromMinute!)} – ${_label(state.toMinute!)}'
                  : 'All day',
              highlighted: active,
              onPressed: () => _pickTime(context),
              onClear: active
                  ? () => context.read<VisitsBloc>().add(
                      const VisitsTimeFilterSet.clear(),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Outlined button with a small caption ("Date") above its value.
class _FilterButton extends StatelessWidget {
  const _FilterButton({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onPressed,
    this.highlighted = false,
    this.onClear,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onPressed;
  final bool highlighted;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
        minimumSize: const Size.fromHeight(48),
        backgroundColor: highlighted ? const Color(0xFFE3F0FC) : Colors.white,
        side: BorderSide(
          color: highlighted ? AppTheme.primary : const Color(0xFFCED4DC),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: AppTheme.muted),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          if (onClear != null)
            IconButton(
              tooltip: 'Clear time filter',
              onPressed: onClear,
              icon: const Icon(Icons.close, size: 18),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}

class _RoundArrow extends StatelessWidget {
  const _RoundArrow({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFFE9ECF0),
        disabledBackgroundColor: const Color(0xFFF1F3F5),
      ),
    );
  }
}

/// Opens Screen 3. The badge shows how many visits are not on the server yet.
class _SyncStatusButton extends StatelessWidget {
  const _SyncStatusButton();

  @override
  Widget build(BuildContext context) {
    final unsynced = context.select((VisitsBloc b) => b.state.unsyncedCount);
    return IconButton(
      key: const Key('sync-status-button'),
      tooltip: 'Sync status',
      icon: Badge(
        isLabelVisible: unsynced > 0,
        label: Text('$unsynced'),
        child: const Icon(Icons.cloud_sync_outlined),
      ),
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const SyncStatusPage())),
    );
  }
}

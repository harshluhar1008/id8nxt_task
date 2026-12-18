import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:id8nxt_task/features/visits/presentation/bloc/visits_bloc.dart';

/// App-bar switch that simulates losing signal (demo only).
class NetworkToggle extends StatelessWidget {
  const NetworkToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final online = context.select((VisitsBloc b) => b.state.online);
    return IconButton(
      key: const Key('network-toggle'),
      tooltip: online ? 'Simulate no signal' : 'Restore signal',
      icon: Icon(
        online ? Icons.wifi : Icons.wifi_off,
        color: online ? null : Theme.of(context).colorScheme.error,
      ),
      onPressed: () =>
          context.read<VisitsBloc>().add(VisitsNetworkToggled(!online)),
    );
  }
}

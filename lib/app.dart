import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:id8nxt_task/core/constants/app_constants.dart';
import 'package:id8nxt_task/core/permissions/permission_gate.dart';
import 'package:id8nxt_task/core/permissions/permission_service.dart';
import 'package:id8nxt_task/core/theme/app_theme.dart';
import 'package:id8nxt_task/features/visits/data/providers/location_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/photo_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_remote_provider.dart';
import 'package:id8nxt_task/features/visits/data/repositories/visit_repository.dart';
import 'package:id8nxt_task/features/visits/presentation/bloc/visits_bloc.dart';
import 'package:id8nxt_task/features/visits/presentation/pages/visits_page.dart';

/// Root widget: global providers, theme and the first page.
///
/// Dependencies are passed in (from get_it in main.dart, or directly from
/// tests) so the widget itself never reaches into the service locator.
class FieldVisitsApp extends StatelessWidget {
  const FieldVisitsApp({
    super.key,
    required this.repository,
    this.simulator,
    this.photoProvider,
    this.locationProvider,
    this.permissions,
  });

  final VisitRepository repository;

  /// The fake backend, so the app bar can simulate losing signal.
  final FakeVisitRemoteProvider? simulator;

  /// Camera / gallery for the shop-front photo. Null hides the photo buttons.
  final PhotoProvider? photoProvider;

  /// GPS for the visit's position. Null hides the Location row.
  final LocationProvider? locationProvider;

  /// Camera + location check at start. Null skips it (web, tests).
  final PermissionService? permissions;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: repository),
        RepositoryProvider<PhotoProvider?>.value(value: photoProvider),
        RepositoryProvider<LocationProvider?>.value(value: locationProvider),
      ],
      child: BlocProvider(
        create: (_) =>
            VisitsBloc(repository: repository, simulator: simulator)
              ..add(const VisitsStarted()),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          title: AppConstants.appName,
          theme: AppTheme.light,
          home: permissions == null
              ? const VisitsPage()
              : PermissionGate(
                  service: permissions!,
                  child: const VisitsPage(),
                ),
        ),
      ),
    );
  }
}

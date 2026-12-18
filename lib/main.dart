import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:id8nxt_task/app.dart';
import 'package:id8nxt_task/core/permissions/permission_service.dart';
import 'package:id8nxt_task/features/visits/data/providers/location_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/photo_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_remote_provider.dart';
import 'package:id8nxt_task/features/visits/data/repositories/visit_repository.dart';
import 'package:id8nxt_task/injection_container.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDependencies();
  runApp(
    FieldVisitsApp(
      repository: sl<VisitRepository>(),
      simulator: sl<FakeVisitRemoteProvider>(),
      // Photos are stored as files, which the web build can't do.
      photoProvider: kIsWeb ? null : sl<PhotoProvider>(),
      locationProvider: sl<LocationProvider>(),
      // The app does not open without camera and location (not on web).
      permissions: kIsWeb ? null : DevicePermissionService(),
    ),
  );
}

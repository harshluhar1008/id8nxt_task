import 'package:get_it/get_it.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:id8nxt_task/core/constants/app_constants.dart';

import 'package:id8nxt_task/features/visits/data/providers/location_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/photo_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_local_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_remote_provider.dart';
import 'package:id8nxt_task/features/visits/data/repositories/visit_repository.dart';

final sl = GetIt.instance;

/// Wires the app together. Swap [FakeVisitRemoteProvider] for a real HTTP
/// provider here when a backend exists; nothing else has to change.
Future<void> initDependencies() async {
  // Local database: Hive (hive_ce). Visits saved by older versions in
  // SharedPreferences are moved into Hive on first load.
  await Hive.initFlutter();
  final box = await Hive.openBox<Map>(HiveVisitLocalProvider.boxName);
  final prefs = SharedPreferencesAsync();

  // Providers
  sl.registerLazySingleton<VisitLocalProvider>(
    () => HiveVisitLocalProvider(
      box,
      readLegacy: () => prefs.getString(AppConstants.visitsStorageKey),
      clearLegacy: () => prefs.remove(AppConstants.visitsStorageKey),
    ),
  );
  sl.registerLazySingleton<FakeVisitRemoteProvider>(
    () => FakeVisitRemoteProvider(),
  );
  sl.registerLazySingleton<PhotoProvider>(() => DevicePhotoProvider());
  sl.registerLazySingleton<LocationProvider>(() => DeviceLocationProvider());
  sl.registerLazySingleton<VisitRemoteProvider>(
    () => sl<FakeVisitRemoteProvider>(),
  );

  // Repositories
  sl.registerLazySingleton<VisitRepository>(
    () => VisitRepository(
      local: sl<VisitLocalProvider>(),
      remote: sl<VisitRemoteProvider>(),
    ),
    dispose: (repo) => repo.dispose(),
  );
}

/// App-wide constants.
abstract final class AppConstants {
  static const appName = 'Field Visits';

  /// SharedPreferences key holding all visits as JSON. Bump the version if
  /// the shape of a stored visit changes.
  /// Where versions before Hive kept visits (SharedPreferences). Only read
  /// once, to move them into Hive.
  static const visitsStorageKey = 'visits.v1';
}

/// Thrown when a visit could not be delivered to the server.
class SyncException implements Exception {
  SyncException(this.message);
  final String message;

  @override
  String toString() => message;
}

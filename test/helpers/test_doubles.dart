import 'package:id8nxt_task/features/visits/data/providers/visit_local_provider.dart';
import 'package:id8nxt_task/features/visits/data/models/visit_model.dart';
import 'package:id8nxt_task/core/errors/exceptions.dart';
import 'package:id8nxt_task/features/visits/data/providers/location_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/photo_provider.dart';
import 'package:id8nxt_task/features/visits/data/providers/visit_remote_provider.dart';

/// An API whose answers the test controls.
class ScriptedApi implements VisitRemoteProvider {
  ScriptedApi({this.latency = Duration.zero});

  final Duration latency;

  /// When false, every upload fails.
  bool online = true;

  /// Every upload attempt, in order (visit ids).
  final List<String> calls = [];
  int _inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<void> upload(Visit visit) async {
    calls.add(visit.id);
    _inFlight++;
    if (_inFlight > maxInFlight) maxInFlight = _inFlight;
    try {
      if (latency > Duration.zero) await Future<void>.delayed(latency);
      if (!online) throw SyncException('No connection');
    } finally {
      _inFlight--;
    }
  }
}

/// A store whose writes can be made to fail.
class BrokenStore extends InMemoryVisitLocalProvider {
  bool failWrites = true;
  bool failReads = false;

  @override
  Future<List<Visit>> loadAll() async {
    if (failReads) throw Exception('disk unreadable');
    return super.loadAll();
  }

  @override
  Future<void> saveAll(List<Visit> visits) async {
    if (failWrites) throw Exception('disk full');
    return super.saveAll(visits);
  }
}

/// Camera / gallery stand-in: returns [nextPath], or throws if [fail].
class FakePhotoProvider implements PhotoProvider {
  FakePhotoProvider({this.nextPath});

  String? nextPath;
  bool fail = false;
  final List<PhotoSource> requests = [];

  @override
  Future<String?> pick(PhotoSource source) async {
    requests.add(source);
    if (fail) throw Exception('camera permission denied');
    return nextPath;
  }
}

/// GPS stand-in: returns [next], or throws [error] if set.
class FakeLocationProvider implements LocationProvider {
  FakeLocationProvider({this.next, this.error});

  GeoPoint? next;
  String? error;
  int calls = 0;

  @override
  Future<GeoPoint> current() async {
    calls++;
    if (error != null) throw LocationException(error!);
    return next!;
  }
}

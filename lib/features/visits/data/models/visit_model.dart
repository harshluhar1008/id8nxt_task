import 'dart:math';

/// What happened at the shop.
enum VisitOutcome {
  orderPlaced('Order placed'),
  followUp('Follow-up needed'),
  noOrder('No order'),
  shopClosed('Shop closed');

  const VisitOutcome(this.label);
  final String label;
}

/// Where a visit is on its way to the server.
enum SyncStatus {
  /// Saved on the phone, not yet sent.
  pending,

  /// A request is in flight right now.
  syncing,

  /// The server has acknowledged it.
  synced,

  /// The last attempt failed. It is sent again only when the agent taps Sync.
  failed,
}

/// Where the agent was when logging the visit (GPS).
class GeoPoint {
  const GeoPoint({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
  });

  final double latitude;
  final double longitude;

  /// Radius of uncertainty reported by the phone, in metres.
  final double? accuracyMeters;

  /// "21.170240, 72.831062"
  String get label =>
      '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';

  Map<String, dynamic> toJson() => {
    'lat': latitude,
    'lng': longitude,
    'accuracy': accuracyMeters,
  };

  static GeoPoint? fromJson(Object? json) {
    if (json is! Map) return null;
    return GeoPoint(
      latitude: (json['lat'] as num).toDouble(),
      longitude: (json['lng'] as num).toDouble(),
      accuracyMeters: (json['accuracy'] as num?)?.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.accuracyMeters == accuracyMeters;

  @override
  int get hashCode => Object.hash(latitude, longitude, accuracyMeters);
}

class Visit {
  Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.note,
    required this.createdAt,
    this.status = SyncStatus.pending,
    this.attempts = 0,
    this.lastError,
    this.photoPath,
    this.location,
  });

  /// Creates a new, unsynced visit with a client-generated id.
  ///
  /// The id is made on the phone so that a retry of the same visit is
  /// recognisable by the server and never creates a duplicate.
  factory Visit.create({
    required String shopName,
    required VisitOutcome outcome,
    required String note,
    required DateTime now,
    String? photoPath,
    GeoPoint? location,
  }) {
    return Visit(
      id: _newId(now),
      shopName: shopName,
      outcome: outcome,
      note: note,
      createdAt: now,
      photoPath: photoPath,
      location: location,
    );
  }

  final String id;
  final String shopName;
  final VisitOutcome outcome;
  final String note;
  final DateTime createdAt;
  final SyncStatus status;

  /// Number of failed send attempts so far.
  final int attempts;
  final String? lastError;

  /// Shop-front photo: a file in the app's own documents folder, or null.
  final String? photoPath;

  /// GPS position when the visit was logged, or null if it wasn't available.
  final GeoPoint? location;

  bool get isSynced => status == SyncStatus.synced;

  Visit copyWith({
    SyncStatus? status,
    int? attempts,
    String? lastError,
    bool clearError = false,
  }) {
    return Visit(
      id: id,
      shopName: shopName,
      outcome: outcome,
      note: note,
      createdAt: createdAt,
      status: status ?? this.status,
      attempts: attempts ?? this.attempts,
      lastError: clearError ? null : (lastError ?? this.lastError),
      photoPath: photoPath,
      location: location,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'shopName': shopName,
    'outcome': outcome.name,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
    'status': status.name,
    'attempts': attempts,
    'lastError': lastError,
    'photoPath': photoPath,
    'location': location?.toJson(),
  };

  factory Visit.fromJson(Map<String, dynamic> json) {
    return Visit(
      id: json['id'] as String,
      shopName: json['shopName'] as String,
      outcome: VisitOutcome.values.byName(json['outcome'] as String),
      note: (json['note'] as String?) ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
      status: SyncStatus.values.byName(json['status'] as String),
      attempts: (json['attempts'] as int?) ?? 0,
      lastError: json['lastError'] as String?,
      photoPath: json['photoPath'] as String?,
      location: GeoPoint.fromJson(json['location']),
    );
  }

  static final _random = Random();

  static String _newId(DateTime now) {
    final rand = List.generate(
      8,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return '${now.microsecondsSinceEpoch}-$rand';
  }
}

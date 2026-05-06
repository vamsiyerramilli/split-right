class Contact {
  const Contact({
    required this.id,
    required this.ownerUserId,
    this.linkedUserId,
    this.linkedUserName,
    this.displayName,
    this.phoneNumber,
    required this.createdAt,
  });

  final String id;
  final String ownerUserId;
  final String? linkedUserId;

  /// Joined from users.name when linkedUserId is set.
  final String? linkedUserName;

  /// Owner-entered name; only used when the contact is not linked.
  final String? displayName;

  final String? phoneNumber;
  final DateTime createdAt;

  /// Resolved display name: linkedUserName takes priority over displayName.
  String? get resolvedName => linkedUserName ?? displayName;

  bool get isLinked => linkedUserId != null;

  factory Contact.fromJson(Map<String, dynamic> json) {
    // The PostgREST join returns users as a map or null.
    final usersRow = json['users'] as Map<String, dynamic>?;

    return Contact(
      id: json['id'] as String,
      ownerUserId: json['owner_user_id'] as String,
      linkedUserId: json['linked_user_id'] as String?,
      linkedUserName: usersRow?['name'] as String?,
      displayName: json['display_name'] as String?,
      phoneNumber: json['phone_number'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Contact copyWith({
    String? id,
    String? ownerUserId,
    Object? linkedUserId = _absent,
    Object? linkedUserName = _absent,
    Object? displayName = _absent,
    Object? phoneNumber = _absent,
    DateTime? createdAt,
  }) {
    return Contact(
      id: id ?? this.id,
      ownerUserId: ownerUserId ?? this.ownerUserId,
      linkedUserId:
          linkedUserId == _absent ? this.linkedUserId : linkedUserId as String?,
      linkedUserName: linkedUserName == _absent
          ? this.linkedUserName
          : linkedUserName as String?,
      displayName:
          displayName == _absent ? this.displayName : displayName as String?,
      phoneNumber:
          phoneNumber == _absent ? this.phoneNumber : phoneNumber as String?,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

// Sentinel for nullable copyWith fields.
const Object _absent = Object();

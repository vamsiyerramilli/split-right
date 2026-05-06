class Tag {
  const Tag({
    required this.id,
    required this.name,
    required this.createdByUserId,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String createdByUserId;
  final DateTime createdAt;

  factory Tag.fromJson(Map<String, dynamic> json) {
    return Tag(
      id: json['id'] as String,
      name: json['name'] as String,
      createdByUserId: json['created_by_user_id'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

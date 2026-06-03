class ExploreCrate {
  final String? id;
  final String userId;
  final String crateType; // 'genre' or 'search'
  final String crateValue;
  final DateTime? createdAt;

  ExploreCrate({
    this.id,
    required this.userId,
    required this.crateType,
    required this.crateValue,
    this.createdAt,
  });

  factory ExploreCrate.fromJson(Map<String, dynamic> json) {
    return ExploreCrate(
      id: json['id'] as String?,
      userId: json['user_id'] as String,
      crateType: json['crate_type'] as String,
      crateValue: json['crate_value'] as String,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'crate_type': crateType,
      'crate_value': crateValue,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  ExploreCrate copyWith({
    String? id,
    String? userId,
    String? crateType,
    String? crateValue,
    DateTime? createdAt,
  }) {
    return ExploreCrate(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      crateType: crateType ?? this.crateType,
      crateValue: crateValue ?? this.crateValue,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  bool get isGenre => crateType == 'genre';
  bool get isSearch => crateType == 'search';
}

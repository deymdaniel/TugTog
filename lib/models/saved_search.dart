class SavedSearch {
  final String? id;
  final String userId;
  final String searchType; // 'genre' or 'search'
  final String searchQuery;
  final DateTime? createdAt;

  SavedSearch({
    this.id,
    required this.userId,
    required this.searchType,
    required this.searchQuery,
    this.createdAt,
  });

  factory SavedSearch.fromJson(Map<String, dynamic> json) {
    return SavedSearch(
      id: json['id'] as String?,
      userId: json['user_id'] as String,
      searchType: json['search_type'] as String,
      searchQuery: json['search_query'] as String,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'search_type': searchType,
      'search_query': searchQuery,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  SavedSearch copyWith({
    String? id,
    String? userId,
    String? searchType,
    String? searchQuery,
    DateTime? createdAt,
  }) {
    return SavedSearch(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      searchType: searchType ?? this.searchType,
      searchQuery: searchQuery ?? this.searchQuery,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  bool get isGenre => searchType == 'genre';
  bool get isSearch => searchType == 'search';
}

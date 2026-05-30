class ScanDefaults {
  final String? price;
  final String? condition;
  final String? gradingMethod;
  final String? notes;
  final bool? takePhotoAfterScan;
  final List<String>? tags;

  ScanDefaults({
    this.price,
    this.condition,
    this.gradingMethod,
    this.notes,
    this.takePhotoAfterScan,
    this.tags,
  });

  ScanDefaults copyWith({
    String? price,
    String? condition,
    String? gradingMethod,
    String? notes,
    bool? takePhotoAfterScan,
    List<String>? tags,
  }) {
    return ScanDefaults(
      price: price ?? this.price,
      condition: condition ?? this.condition,
      gradingMethod: gradingMethod ?? this.gradingMethod,
      notes: notes ?? this.notes,
      takePhotoAfterScan: takePhotoAfterScan ?? this.takePhotoAfterScan,
      tags: tags ?? this.tags,
    );
  }

  bool get isEmpty =>
      price == null &&
      condition == null &&
      gradingMethod == null &&
      notes == null &&
      (tags == null || tags!.isEmpty) &&
      (takePhotoAfterScan == null || takePhotoAfterScan == false);
}

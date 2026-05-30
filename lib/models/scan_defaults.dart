class ScanDefaults {
  final String? price;
  final String? condition;
  final String? gradingMethod;
  final String? notes;
  final bool? takePhotoAfterScan;

  ScanDefaults({
    this.price,
    this.condition,
    this.gradingMethod,
    this.notes,
    this.takePhotoAfterScan,
  });

  ScanDefaults copyWith({
    String? price,
    String? condition,
    String? gradingMethod,
    String? notes,
    bool? takePhotoAfterScan,
  }) {
    return ScanDefaults(
      price: price ?? this.price,
      condition: condition ?? this.condition,
      gradingMethod: gradingMethod ?? this.gradingMethod,
      notes: notes ?? this.notes,
      takePhotoAfterScan: takePhotoAfterScan ?? this.takePhotoAfterScan,
    );
  }

  bool get isEmpty =>
      price == null &&
      condition == null &&
      gradingMethod == null &&
      notes == null &&
      (takePhotoAfterScan == null || takePhotoAfterScan == false);
}

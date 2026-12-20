import 'package:flutter/foundation.dart';

@immutable
class ScanQueueItem {
  final String id;
  final String barcode;
  final String mediaType;
  final int quantity;
  final double? price;
  final String conditionGrade;
  final bool isPlayTested;
  final String? customImage;
  final List<String> customImages;
  final Map<String, dynamic>? metadata;

  const ScanQueueItem({
    required this.id,
    required this.barcode,
    this.mediaType = 'Vinyl',
    this.quantity = 1,
    this.price,
    this.conditionGrade = 'VG+',
    this.isPlayTested = false,
    this.customImage,
    this.customImages = const [],
    this.metadata,
  });

  String? get title => metadata?['title'] as String?;
  String? get artist => metadata?['artist'] as String?;
  String? get coverUrl => metadata?['cover_image'] as String?;

  ScanQueueItem copyWith({
    String? id,
    String? barcode,
    String? mediaType,
    int? quantity,
    double? price,
    String? conditionGrade,
    bool? isPlayTested,
    String? customImage,
    List<String>? customImages,
    Map<String, dynamic>? metadata,
  }) {
    return ScanQueueItem(
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      mediaType: mediaType ?? this.mediaType,
      quantity: quantity ?? this.quantity,
      price: price ?? this.price,
      conditionGrade: conditionGrade ?? this.conditionGrade,
      isPlayTested: isPlayTested ?? this.isPlayTested,
      customImage: customImage ?? this.customImage,
      customImages: customImages ?? this.customImages,
      metadata:
          metadata ??
          (this.metadata != null
              ? Map<String, dynamic>.from(this.metadata!)
              : null),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'barcode': barcode,
      'media_type': mediaType,
      'quantity': quantity,
      'price': price,
      'condition_grade': conditionGrade,
      'is_play_tested': isPlayTested,
      'custom_image': customImage,
      'custom_images': customImages,
      'data': metadata,
    };
  }

  factory ScanQueueItem.fromMap(Map<String, dynamic> map) {
    final rawCustomImages = map['custom_images'] as List?;
    final customImages = rawCustomImages != null
        ? List<String>.from(rawCustomImages)
        : <String>[];

    final rawData = map['data'] as Map?;
    final metadata = rawData != null
        ? Map<String, dynamic>.from(rawData)
        : null;

    final rawPrice = map['price'];
    double? price;
    if (rawPrice != null) {
      if (rawPrice is num) {
        price = rawPrice.toDouble();
      } else if (rawPrice is String) {
        price = double.tryParse(rawPrice);
      }
    }

    return ScanQueueItem(
      id:
          (map['id'] as String?) ??
          'item_${DateTime.now().microsecondsSinceEpoch}',
      barcode: (map['barcode'] as String?) ?? '',
      mediaType: (map['media_type'] as String?) ?? 'Vinyl',
      quantity: (map['quantity'] as int?) ?? 1,
      price: price,
      conditionGrade: (map['condition_grade'] as String?) ?? 'VG+',
      isPlayTested: (map['is_play_tested'] as bool?) ?? false,
      customImage: map['custom_image'] as String?,
      customImages: customImages,
      metadata: metadata,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScanQueueItem &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          barcode == other.barcode &&
          mediaType == other.mediaType &&
          quantity == other.quantity &&
          price == other.price &&
          conditionGrade == other.conditionGrade &&
          isPlayTested == other.isPlayTested &&
          customImage == other.customImage &&
          listEquals(customImages, other.customImages) &&
          mapEquals(metadata, other.metadata);

  @override
  int get hashCode =>
      id.hashCode ^
      barcode.hashCode ^
      mediaType.hashCode ^
      quantity.hashCode ^
      price.hashCode ^
      conditionGrade.hashCode ^
      isPlayTested.hashCode ^
      customImage.hashCode ^
      Object.hashAll(customImages);
}

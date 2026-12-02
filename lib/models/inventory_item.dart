/// Inventory item model. Field names match the web dashboard backup format.
class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.name,
    this.category = 'supply',
    this.quantity = 0,
    this.minQuantity = 0,
    this.unit = '',
    this.expiryDate = '',
    this.notes = '',
  });

  /// Firestore document id.
  final String id;

  final String name;

  /// 'medicine' | 'supply'.
  final String category;

  final int quantity;
  final int minQuantity;
  final String unit;

  /// Expiry date as `YYYY-MM-DD` (may be empty).
  final String expiryDate;

  final String notes;

  /// True when stock is at or below the minimum threshold.
  bool get isLowStock => quantity <= minQuantity;

  factory InventoryItem.fromMap(Map<String, dynamic> map, String id) {
    return InventoryItem(
      id: id,
      name: map['name'] as String? ?? '',
      category: map['category'] as String? ?? 'supply',
      quantity: (map['quantity'] as num?)?.toInt() ?? 0,
      minQuantity: (map['minQuantity'] as num?)?.toInt() ?? 0,
      unit: map['unit'] as String? ?? '',
      expiryDate: map['expiryDate'] as String? ?? '',
      notes: map['notes'] as String? ?? '',
    );
  }

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return InventoryItem.fromMap(json, id is String ? id : '');
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'category': category,
      'quantity': quantity,
      'minQuantity': minQuantity,
      'unit': unit,
      'expiryDate': expiryDate,
      'notes': notes,
    };
  }

  Map<String, dynamic> toJson() => {'id': id, ...toMap()};

  InventoryItem copyWith({
    String? id,
    String? name,
    String? category,
    int? quantity,
    int? minQuantity,
    String? unit,
    String? expiryDate,
    String? notes,
  }) {
    return InventoryItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      minQuantity: minQuantity ?? this.minQuantity,
      unit: unit ?? this.unit,
      expiryDate: expiryDate ?? this.expiryDate,
      notes: notes ?? this.notes,
    );
  }
}

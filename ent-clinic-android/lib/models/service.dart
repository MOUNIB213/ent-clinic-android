/// Service (price-list item) model. Field names match the web dashboard.
class Service {
  const Service({
    required this.id,
    required this.name,
    required this.price,
    this.durationMin = 20,
  });

  /// Firestore document id.
  final String id;

  final String name;
  final num price;

  /// Consultation duration in minutes (default 20).
  final int durationMin;

  factory Service.fromMap(Map<String, dynamic> map, String id) {
    return Service(
      id: id,
      name: map['name'] as String? ?? '',
      price: map['price'] as num? ?? 0,
      durationMin: (map['durationMin'] as num?)?.toInt() ?? 20,
    );
  }

  factory Service.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return Service.fromMap(json, id is String ? id : '');
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'price': price,
      'durationMin': durationMin,
    };
  }

  Map<String, dynamic> toJson() => {'id': id, ...toMap()};

  Service copyWith({
    String? id,
    String? name,
    num? price,
    int? durationMin,
  }) {
    return Service(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      durationMin: durationMin ?? this.durationMin,
    );
  }
}

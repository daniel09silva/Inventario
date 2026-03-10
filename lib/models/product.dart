import 'category.dart';

class Product {
  final String id;
  final String name;
  final String? description;
  final String? barcode;
  final double price;
  final int stockQuantity;
  final String? categoryId;
  final Category? category;

  Product({
    required this.id,
    required this.name,
    this.description,
    this.barcode,
    required this.price,
    required this.stockQuantity,
    this.categoryId,
    this.category,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      barcode: json['barcode'] as String?,
      price: (json['price'] as num).toDouble(),
      stockQuantity: json['stock_quantity'] as int? ?? 0,
      categoryId: json['category_id'] as String?,
      category: json['categories'] != null ? Category.fromJson(json['categories']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'name': name,
      if (description != null) 'description': description,
      if (barcode != null) 'barcode': barcode,
      'price': price,
      'stock_quantity': stockQuantity,
      if (categoryId != null) 'category_id': categoryId,
    };
  }

  Product copyWith({
    String? id,
    String? name,
    String? description,
    String? barcode,
    double? price,
    int? stockQuantity,
    String? categoryId,
    Category? category,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      barcode: barcode ?? this.barcode,
      price: price ?? this.price,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      categoryId: categoryId ?? this.categoryId,
      category: category ?? this.category,
    );
  }
}

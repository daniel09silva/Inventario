import 'product.dart';

class InventoryTransaction {
  final String id;
  final String productId;
  final String transactionType; // 'IN' or 'OUT'
  final int quantity;
  final DateTime transactionDate;
  final String? notes;
  final Product? product;
  final String? userEmail;
  final String? empresaId;
  final String? boxName;
  final int? unitsPerBox;

  InventoryTransaction({
    required this.id,
    required this.productId,
    required this.transactionType,
    required this.quantity,
    required this.transactionDate,
    this.notes,
    this.product,
    this.userEmail,
    this.empresaId,
    this.boxName,
    this.unitsPerBox,
  });

  factory InventoryTransaction.fromJson(Map<String, dynamic> json) {
    return InventoryTransaction(
      id: json['id'] as String,
      productId: json['product_id'] as String,
      transactionType: json['transaction_type'] as String,
      quantity: json['quantity'] as int,
      transactionDate: DateTime.parse(json['transaction_date'] as String),
      notes: json['notes'] as String?,
      product: json['products'] != null ? Product.fromJson(json['products']) : null,
      userEmail: json['profiles'] != null ? json['profiles']['email'] as String : null,
      empresaId: json['empresa_id'] as String?,
      boxName: json['box_name'] as String?,
      unitsPerBox: json['units_per_box'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'product_id': productId,
      'transaction_type': transactionType,
      'quantity': quantity,
      'transaction_date': transactionDate.toIso8601String(),
      if (notes != null) 'notes': notes,
      'empresa_id': empresaId,
      'box_name': boxName,
      'units_per_box': unitsPerBox,
      // user_id is automatically assigned by DB default or by Repository.
    };
  }

  InventoryTransaction copyWith({
    String? id,
    String? productId,
    String? transactionType,
    int? quantity,
    DateTime? transactionDate,
    String? notes,
    Product? product,
    String? userEmail,
    String? empresaId,
    String? boxName,
    int? unitsPerBox,
  }) {
    return InventoryTransaction(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      transactionType: transactionType ?? this.transactionType,
      quantity: quantity ?? this.quantity,
      transactionDate: transactionDate ?? this.transactionDate,
      notes: notes ?? this.notes,
      product: product ?? this.product,
      userEmail: userEmail ?? this.userEmail,
      empresaId: empresaId ?? this.empresaId,
      boxName: boxName ?? this.boxName,
      unitsPerBox: unitsPerBox ?? this.unitsPerBox,
    );
  }
}

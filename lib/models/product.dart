class Product {
  final String id;
  final String nombre;
  final String? codigoBarras;
  final double precio;
  final int stock;
  final int alertaStockBajo;
  final String? descripcion;
  final dynamic category;
  final String? categoryId;
  final String? empresaId;

  Product({
    required this.id,
    required this.nombre,
    this.codigoBarras,
    required this.precio,
    required this.stock,
    this.alertaStockBajo = 5,
    this.descripcion,
    this.category,
    this.categoryId,
    this.empresaId,
  });

  // Getters alias en inglés para compatibilidad con las pantallas existentes
  String get name => nombre;
  String? get barcode => codigoBarras;
  double get price => precio;
  int get stockQuantity => stock;
  String? get description => descripcion;

  /// Factory que acepta tanto el esquema de Supabase (name, price, stock_quantity)
  /// como el esquema SQLite local (nombre, precio, stock).
  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] ?? '',
      nombre: json['nombre'] ?? json['name'] ?? '',
      codigoBarras: json['codigo_barras'] ?? json['barcode'],
      precio: _toDouble(json['precio'] ?? json['price'] ?? 0),
      stock: _toInt(json['stock'] ?? json['stock_quantity'] ?? 0),
      alertaStockBajo: _toInt(json['alerta_stock_bajo'] ?? 5),
      descripcion: json['descripcion'] ?? json['description'],
      categoryId: json['category_id'],
      category: json['categories'] ?? json['category'],
      empresaId: json['empresa_id'],
    );
  }

  /// Convierte a JSON compatible con Supabase (products table)
  Map<String, dynamic> toJson() {
    return {
      'name': nombre,
      'barcode': codigoBarras,
      'price': precio,
      'stock_quantity': stock,
      'description': descripcion,
      'category_id': categoryId,
      'empresa_id': empresaId,
    };
  }

  /// Convierte a Map para SQLite local
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nombre': nombre,
      'codigo_barras': codigoBarras,
      'precio': precio,
      'stock': stock,
      'alerta_stock_bajo': alertaStockBajo,
    };
  }

  Product copyWith({
    String? id,
    String? nombre,
    String? codigoBarras,
    double? precio,
    int? stock,
    int? alertaStockBajo,
    String? descripcion,
    dynamic category,
    String? categoryId,
    String? empresaId,
  }) {
    return Product(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      codigoBarras: codigoBarras ?? this.codigoBarras,
      precio: precio ?? this.precio,
      stock: stock ?? this.stock,
      alertaStockBajo: alertaStockBajo ?? this.alertaStockBajo,
      descripcion: descripcion ?? this.descripcion,
      category: category ?? this.category,
      categoryId: categoryId ?? this.categoryId,
      empresaId: empresaId ?? this.empresaId,
    );
  }

  static double _toDouble(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }
}
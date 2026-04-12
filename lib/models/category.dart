class Category {
  final String id;
  final String name;
  final String? description;
  final String? empresaId;

  Category({
    required this.id,
    required this.name,
    this.description,
    this.empresaId,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      empresaId: json['empresa_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'name': name,
      if (description != null) 'description': description,
      if (empresaId != null) 'empresa_id': empresaId,
    };
  }

  Category copyWith({
    String? id,
    String? name,
    String? description,
    String? empresaId,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      empresaId: empresaId ?? this.empresaId,
    );
  }
}

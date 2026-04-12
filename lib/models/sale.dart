class Sale {
  final String id;
  final DateTime fecha;
  final double total;
  final String metodoPago;
  final bool synced;

  Sale({
    required this.id,
    required this.fecha,
    required this.total,
    required this.metodoPago,
    this.synced = false,
  });

  factory Sale.fromMap(Map<String, dynamic> map) {
    return Sale(
      id: map['id'],
      fecha: DateTime.parse(map['fecha']),
      total: (map['total'] as num).toDouble(),
      metodoPago: map['metodo_pago'],
      synced: map['synced'] == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fecha': fecha.toIso8601String(),
      'total': total,
      'metodo_pago': metodoPago,
      'synced': synced ? 1 : 0,
    };
  }
}

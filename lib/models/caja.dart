class Caja {
  final String id;
  final DateTime fechaApertura;
  final double montoApertura;
  final DateTime? fechaCierre;
  final double? montoCierre;
  final double totalIngresos;
  final String estado; // 'abierta', 'cerrada'

  Caja({
    required this.id,
    required this.fechaApertura,
    required this.montoApertura,
    this.fechaCierre,
    this.montoCierre,
    this.totalIngresos = 0,
    required this.estado,
  });

  factory Caja.fromMap(Map<String, dynamic> map) {
    return Caja(
      id: map['id'],
      fechaApertura: DateTime.parse(map['fecha_apertura']),
      montoApertura: (map['monto_apertura'] as num).toDouble(),
      fechaCierre: map['fecha_cierre'] != null ? DateTime.parse(map['fecha_cierre']) : null,
      montoCierre: map['monto_cierre'] != null ? (map['monto_cierre'] as num).toDouble() : null,
      totalIngresos: (map['total_ingresos'] as num).toDouble(),
      estado: map['estado'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fecha_apertura': fechaApertura.toIso8601String(),
      'monto_apertura': montoApertura,
      'fecha_cierre': fechaCierre?.toIso8601String(),
      'monto_cierre': montoCierre,
      'total_ingresos': totalIngresos,
      'estado': estado,
    };
  }
}

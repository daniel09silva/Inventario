import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CajaScreen extends StatefulWidget {
  const CajaScreen({super.key});

  @override
  State<CajaScreen> createState() => _CajaScreenState();
}

class _CajaScreenState extends State<CajaScreen> {
  final _client = Supabase.instance.client;
  Map<String, dynamic>? _cajaActual;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkCaja();
  }

  Future<void> _checkCaja() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await _client
          .from('caja')
          .select()
          .eq('estado', 'abierta')
          .order('fecha_apertura', ascending: false)
          .limit(1);
      setState(() {
        _cajaActual = results.isNotEmpty ? results.first : null;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error al verificar caja: $e');
      setState(() {
        _error = 'Error al cargar estado de caja: $e';
        _isLoading = false;
      });
    }
  }

  void _abrirCaja() {
    final montoController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apertura de Caja'),
        content: TextField(
          controller: montoController,
          decoration: const InputDecoration(labelText: 'Monto Inicial (S/)'),
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              try {
                final monto = double.tryParse(montoController.text) ?? 0.0;
                await _client.from('caja').insert({
                  'fecha_apertura': DateTime.now().toIso8601String(),
                  'monto_apertura': monto,
                  'estado': 'abierta',
                  'total_ingresos': 0.0,
                });
                if (mounted) Navigator.pop(ctx);
                _checkCaja();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error al abrir caja: $e')),
                  );
                }
              }
            },
            child: const Text('Abrir'),
          ),
        ],
      ),
    );
  }

  Future<void> _cerrarCaja() async {
    if (_cajaActual == null) return;

    try {
      // Calcular ventas desde la apertura
      final salesResults = await _client
          .from('ventas')
          .select('total')
          .gte('fecha', _cajaActual!['fecha_apertura']);
      
      double totalVentas = 0;
      for (var s in salesResults) {
        totalVentas += (s['total'] as num).toDouble();
      }

      final montoApertura = (_cajaActual!['monto_apertura'] as num).toDouble();
      final montoCierre = montoApertura + totalVentas;

      await _client.from('caja').update({
        'monto_cierre': montoCierre,
        'total_ingresos': totalVentas,
        'fecha_cierre': DateTime.now().toIso8601String(),
        'estado': 'cerrada',
      }).eq('id', _cajaActual!['id']);

      _checkCaja();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Caja cerrada. Total Ingresos: S/ ${totalVentas.toStringAsFixed(2)}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cerrar caja: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Caja')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 48),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(onPressed: _checkCaja, child: const Text('Reintentar')),
                  ],
                ))
              : Center(
                  child: _cajaActual == null
                      ? ElevatedButton.icon(
                          icon: const Icon(Icons.lock_open),
                          label: const Text('ABRIR CAJA'),
                          onPressed: _abrirCaja,
                          style: ElevatedButton.styleFrom(minimumSize: const Size(200, 60)),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle, color: Colors.green, size: 80),
                            const SizedBox(height: 20),
                            const Text('Caja Abierta', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                            Text('Desde: ${_cajaActual!['fecha_apertura']}'),
                            Text('Monto Inicial: S/ ${_cajaActual!['monto_apertura']}', style: const TextStyle(fontSize: 18)),
                            const SizedBox(height: 40),
                            ElevatedButton.icon(
                              icon: const Icon(Icons.lock),
                              label: const Text('CERRAR CAJA'),
                              onPressed: _cerrarCaja,
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, minimumSize: const Size(200, 60)),
                            ),
                          ],
                        ),
                ),
    );
  }
}

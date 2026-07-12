import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'main_navigation_screen.dart';
import 'dart:io';
import 'package:excel/excel.dart' as xls;
import '../services/auth_service.dart';
import '../core/theme.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class ReportesScreen extends StatefulWidget {
  const ReportesScreen({super.key});

  @override
  State<ReportesScreen> createState() => _ReportesScreenState();
}

class _ReportesScreenState extends State<ReportesScreen> {
  final _client = Supabase.instance.client;
  double _ventasMes = 0.0;
  int _totalProductos = 0;
  int _stockBajo = 0;
  List<Map<String, dynamic>> _ventasRecientes = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReportes();
  }

  Future<void> _loadReportes() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) {
        setState(() {
          _error = 'Sesión sin empresa vinculada.';
          _isLoading = false;
        });
        return;
      }

      // Total de productos (filtrado por empresa)
      final prods = await _client.from('products').select('id').eq('empresa_id', empresaId);
      _totalProductos = prods.length;

      // Productos con stock bajo (filtrado por empresa)
      final lowStock = await _client.from('products').select('id').eq('empresa_id', empresaId).lt('stock_quantity', 5);
      _stockBajo = lowStock.length;

      // Ventas del mes
      
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1).toIso8601String();
      final salesRes = await _client
          .from('ventas')
          .select('*, detalle_ventas(*, products(name))')
          .eq('empresa_id', empresaId)
          .eq('estado', 'PAGADO')
          .gte('fecha', startOfMonth)
          .order('fecha', ascending: false);

      double total = 0;
      for (var s in salesRes) {
        total += (s['total'] as num).toDouble();
      }
      _ventasMes = total;
      _ventasRecientes = List<Map<String, dynamic>>.from(salesRes.take(20));

      setState(() => _isLoading = false);
    } catch (e) {
      debugPrint('Error cargando reportes: $e');
      setState(() {
        _error = 'Error al cargar reportes: $e';
        _isLoading = false;
      });
    }
  }

  void _showLowStockProducts() async {
    try {
      final empId = AuthService().currentEmpresaId;
      if (empId == null) return;
      final data = await _client.from('products')
          .select('name, stock_quantity, barcode')
          .eq('empresa_id', empId)
          .lt('stock_quantity', 5)
          .order('stock_quantity');

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('⚠️ Productos con Stock Bajo'),
          content: SizedBox(
            width: double.maxFinite,
            child: data.isEmpty
                ? const Text('No hay productos con stock bajo')
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: data.length,
                    itemBuilder: (_, i) {
                      final p = data[i];
                      return ListTile(
                        leading: const Icon(Icons.warning_amber, color: Colors.orange),
                        title: Text(p['name'] ?? ''),
                        subtitle: Text('SKU: ${p['barcode'] ?? 'N/A'}'),
                        trailing: Text('${p['stock_quantity']} uds', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                      );
                    },
                  ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
        ),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  void _showSaleDetailModal(Map<String, dynamic> sale) {
    final details = sale['detalle_ventas'] as List? ?? [];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Detalle de Venta'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('ID Venta'),
                subtitle: Text(sale['id'].toString().substring(0, 8)),
                trailing: Text(DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(sale['fecha']).toLocal())),
              ),
              const Divider(),
              ...details.map((d) {
                final prodName = d['products']?['name'] ?? 'Producto';
                return ListTile(
                  title: Text(prodName),
                  subtitle: Text('${d['cantidad']} x S/ ${(d['precio_unitario'] as num).toStringAsFixed(2)}'),
                  trailing: Text('S/ ${(d['subtotal'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                );
              }),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('TOTAL:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    Text('S/ ${(sale['total'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.green)),
                  ],
                ),
              ),
              Text('Método: ${sale['metodo_pago']}', style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    );
  }

  // Lógica de exportación (Duplicada del Dashboard por simplicidad o se podría extraer a un servicio)
  Future<void> _exportExcel() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime.now();
    
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) return;
      
      final sales = await _client.from('ventas')
          .select('*, detalle_ventas(*, products(name))')
          .eq('empresa_id', empresaId)
          .eq('estado', 'PAGADO')
          .gte('fecha', start.toIso8601String())
          .lte('fecha', end.toIso8601String())
          .order('fecha', ascending: false);

      if (sales.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay ventas este mes')));
        return;
      }

      final excel = xls.Excel.createExcel();
      final sheet = excel['Ventas_Mes'];
      sheet.appendRow([
        xls.TextCellValue('Fecha'),
        xls.TextCellValue('ID Venta'),
        xls.TextCellValue('Producto'),
        xls.TextCellValue('Cant.'),
        xls.TextCellValue('P. Unit'),
        xls.TextCellValue('Subtotal'),
        xls.TextCellValue('Pago'),
      ]);
      for (var s in sales) {
        final details = s['detalle_ventas'] as List? ?? [];
        for (var d in details) {
          sheet.appendRow([
            xls.TextCellValue(s['fecha']),
            xls.TextCellValue(s['id'].toString().substring(0, 8)),
            xls.TextCellValue(d['products']?['name'] ?? 'Desconocido'),
            xls.IntCellValue(d['cantidad'] as int),
            xls.DoubleCellValue((d['precio_unitario'] as num).toDouble()),
            xls.DoubleCellValue((d['subtotal'] as num).toDouble()),
            xls.TextCellValue(s['metodo_pago'] ?? ''),
          ]);
        }
      }

      final dir = await getApplicationDocumentsDirectory();
      final path = '${dir.path}/reporte_${DateFormat('MMM').format(now)}.xlsx';
      final file = File(path);
      final bytes = excel.encode();
      if (bytes != null) {
        await file.writeAsBytes(bytes);
        await Share.shareXFiles([XFile(path)], text: 'Reporte del Mes');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Reportes de Ventas', style: TextStyle(fontSize: 18)),
            if (AuthService().currentEmpresaNombre != null)
              Text(
                AuthService().currentEmpresaNombre!,
                style: const TextStyle(fontSize: 12, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
              ),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadReportes),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError()
              : RefreshIndicator(
                  onRefresh: _loadReportes,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStatCard('Ventas del Mes', 'S/ ${_ventasMes.toStringAsFixed(2)}', Icons.trending_up_rounded, AppTheme.accentGreen, null),
                        const SizedBox(height: 12),
                        _buildStatCard('Total Productos', '$_totalProductos', Icons.inventory_2_rounded, AppTheme.accentBlue, () {
                          final nav = context.findAncestorStateOfType<MainNavigationScreenState>();
                          nav?.changeTab(3);
                        }),
                        const SizedBox(height: 12),
                        _buildStatCard('Stock Bajo', '$_stockBajo', Icons.warning_amber_rounded, AppTheme.accentOrange, _showLowStockProducts),
                        const SizedBox(height: 24),
                        
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Exportar Reporte', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                            ElevatedButton.icon(
                              onPressed: _exportExcel,
                              icon: const Icon(Icons.table_chart_outlined),
                              label: const Text('Exportar Excel'),
                            ),
                          ],
                        ),
                        const Divider(),
                        const SizedBox(height: 10),
                        
                        const Text('Ventas Recientes', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        _buildSalesTable(),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildError() {
    return Center(child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.error_outline, color: Colors.red, size: 48),
        const SizedBox(height: 12),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center)),
        const SizedBox(height: 12),
        ElevatedButton(onPressed: _loadReportes, child: const Text('Reintentar')),
      ],
    ));
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        child: ListTile(
          leading: Icon(icon, color: color, size: 36),
          title: Text(title, style: const TextStyle(fontSize: 16)),
          trailing: Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
        ),
      ),
    );
  }

  Widget _buildSalesTable() {
    if (_ventasRecientes.isEmpty) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No hay ventas registradas este mes', style: TextStyle(color: Colors.grey))));
    }
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade800), borderRadius: BorderRadius.circular(8)),
      child: DataTable(
        columnSpacing: 10,
        columns: const [
          DataColumn(label: Text('#')),
          DataColumn(label: Text('Fecha')),
          DataColumn(label: Text('Total')),
          DataColumn(label: Text('Pago')),
          DataColumn(label: Text('Ver')),
        ],
        rows: List.generate(_ventasRecientes.length, (idx) {
          final v = _ventasRecientes[idx];
          String fecha = '';
          try { fecha = DateFormat('dd/MM').format(DateTime.parse(v['fecha']).toLocal()); } catch (_) { fecha = '-'; }

          return DataRow(cells: [
            DataCell(Text('${idx + 1}')),
            DataCell(Text(fecha, style: const TextStyle(fontSize: 12))),
            DataCell(Text('S/ ${(v['total'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green))),
            DataCell(Text(v['metodo_pago'] ?? '-')),
            DataCell(IconButton(
              icon: const Icon(Icons.visibility_outlined, color: AppTheme.accentGreen, size: 20),
              onPressed: () => _showSaleDetailModal(v),
            )),
          ]);
        }),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'package:excel/excel.dart' as xls;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:go_router/go_router.dart';
import 'main_navigation_screen.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';
import 'package:flutter_animate/flutter_animate.dart';

class DashboardPosScreen extends StatefulWidget {
  const DashboardPosScreen({super.key});

  @override
  State<DashboardPosScreen> createState() => _DashboardPosScreenState();
}

class _DashboardPosScreenState extends State<DashboardPosScreen> {
  final _client = Supabase.instance.client;

  bool _isLoading = true;
  String? _error;

  double _ventasMes = 0.0;
  int _totalProductos = 0;
  int _stockBajo = 0;
  List<Map<String, dynamic>> _ventasRecientes = [];
  List<double> _ventasMensuales = List.filled(12, 0.0);
  int _selectedYear = DateTime.now().year;

  // Para exportar
  DateTime? _exportFrom;
  DateTime? _exportTo;

  static const _monthLabels = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) {
        setState(() {
          _error = 'Sesión sin empresa vinculada. Contacte al administrador.';
          _isLoading = false;
        });
        return;
      }

      final now = DateTime.now();
      final startOfMonth  = DateTime(now.year, now.month, 1).toIso8601String();
      final startOfYear   = DateTime(_selectedYear, 1, 1).toIso8601String();
      final endOfYear     = DateTime(_selectedYear + 1, 1, 1).toIso8601String();

      // ── 4 queries en paralelo en lugar de 16 secuenciales ──────────
      final results = await Future.wait([
        // 1. Productos (total + stock bajo — una sola query)
        _client.from('products')
            .select('id, stock_quantity')
            .eq('empresa_id', empresaId),
        // 2. Ventas del mes actual
        _client.from('ventas')
            .select('total')
            .eq('empresa_id', empresaId)
            .eq('estado', 'PAGADO')
            .gte('fecha', startOfMonth),
        // 3. Ventas recientes con detalle
        _client.from('ventas')
            .select('*, detalle_ventas(*, products(name))')
            .eq('empresa_id', empresaId)
            .eq('estado', 'PAGADO')
            .order('fecha', ascending: false)
            .limit(10),
        // 4. Todas las ventas del año (se agrupa por mes en el cliente)
        _client.from('ventas')
            .select('total, fecha')
            .eq('empresa_id', empresaId)
            .eq('estado', 'PAGADO')
            .gte('fecha', startOfYear)
            .lt('fecha', endOfYear),
      ]);

      // Procesar productos
      final allProducts = results[0] as List;
      _totalProductos = allProducts.length;
      _stockBajo      = allProducts.where((p) => (p['stock_quantity'] as num) < 5).length;

      // Procesar ventas del mes
      _ventasMes = _sumTotal(results[1] as List);

      // Procesar ventas recientes
      _ventasRecientes = List<Map<String, dynamic>>.from(results[2] as List);

      // Agrupar ventas del año por mes (client-side, sin queries extra)
      _ventasMensuales = List.filled(12, 0.0);
      for (final sale in results[3] as List) {
        try {
          final mes = DateTime.parse(sale['fecha']).toLocal().month - 1;
          _ventasMensuales[mes] += (sale['total'] as num).toDouble();
        } catch (_) {}
      }

      setState(() => _isLoading = false);
    } catch (e) {
      setState(() {
        _error = 'Error al cargar dashboard: $e';
        _isLoading = false;
      });
    }
  }

  double _sumTotal(List<dynamic> rows) {
    double total = 0;
    for (var r in rows) { total += (r['total'] as num).toDouble(); }
    return total;
  }

  /// Recarga solo el gráfico al cambiar de año (1 query en lugar de 12)
  Future<void> _loadYearlyChart() async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return;

    final startOfYear = DateTime(_selectedYear, 1, 1).toIso8601String();
    final endOfYear   = DateTime(_selectedYear + 1, 1, 1).toIso8601String();

    try {
      final sales = await _client.from('ventas')
          .select('total, fecha')
          .eq('empresa_id', empresaId)
          .eq('estado', 'PAGADO')
          .gte('fecha', startOfYear)
          .lt('fecha', endOfYear);

      _ventasMensuales = List.filled(12, 0.0);
      for (final sale in sales) {
        try {
          final mes = DateTime.parse(sale['fecha']).toLocal().month - 1;
          _ventasMensuales[mes] += (sale['total'] as num).toDouble();
        } catch (_) {}
      }
    } catch (_) {}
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

  void _showLowStockProducts() async {
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) return;
      
      final data = await _client.from('products')
          .select('name, stock_quantity, barcode')
          .eq('empresa_id', empresaId)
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

  // --- EXPORTAR REPORTES ---
  Future<void> _showExportDialog() async {
    _exportFrom = DateTime(DateTime.now().year, DateTime.now().month, 1);
    _exportTo = DateTime.now();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('📊 Exportar Reporte de Ventas'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Desde:'),
                subtitle: Text(_exportFrom != null ? DateFormat('dd/MM/yyyy').format(_exportFrom!) : 'Seleccionar'),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final d = await showDatePicker(context: ctx, initialDate: _exportFrom!, firstDate: DateTime(2020), lastDate: DateTime.now());
                  if (d != null) setDialogState(() => _exportFrom = d);
                },
              ),
              ListTile(
                title: const Text('Hasta:'),
                subtitle: Text(_exportTo != null ? DateFormat('dd/MM/yyyy').format(_exportTo!) : 'Seleccionar'),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final d = await showDatePicker(context: ctx, initialDate: _exportTo!, firstDate: DateTime(2020), lastDate: DateTime.now());
                  if (d != null) setDialogState(() => _exportTo = d);
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.table_chart),
                      label: const Text('Excel'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                      onPressed: () { Navigator.pop(ctx); _exportExcel(); },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('PDF'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                      onPressed: () { Navigator.pop(ctx); _exportPdf(); },
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar'))],
        ),
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _fetchSalesForExport() async {
    if (_exportFrom == null || _exportTo == null) return [];
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return [];
    
    final endDate = DateTime(_exportTo!.year, _exportTo!.month, _exportTo!.day, 23, 59, 59);
    final data = await _client.from('ventas')
        .select('*, detalle_ventas(*, products(name))')
        .eq('empresa_id', empresaId)
        .eq('estado', 'PAGADO')
        .gte('fecha', _exportFrom!.toIso8601String())
        .lte('fecha', endDate.toIso8601String())
        .order('fecha', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> _exportExcel() async {
    try {
      final sales = await _fetchSalesForExport();
      if (sales.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay ventas en ese rango')));
        return;
      }

      final excel = xls.Excel.createExcel();
      final sheet = excel['Ventas'];
      sheet.appendRow([
        xls.TextCellValue('Fecha'),
        xls.TextCellValue('ID Venta'),
        xls.TextCellValue('Producto'),
        xls.TextCellValue('Cant.'),
        xls.TextCellValue('P. Unit'),
        xls.TextCellValue('Subtotal'),
        xls.TextCellValue('Método Pago'),
      ]);

      for (var s in sales) {
        String fecha = '';
        try { fecha = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(s['fecha']).toLocal()); } catch (_) { fecha = s['fecha']?.toString() ?? ''; }
        
        final details = s['detalle_ventas'] as List? ?? [];
        for (var d in details) {
          sheet.appendRow([
            xls.TextCellValue(fecha),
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
      final path = '${dir.path}/reporte_ventas_${DateFormat('yyyyMMdd').format(_exportFrom!)}_${DateFormat('yyyyMMdd').format(_exportTo!)}.xlsx';
      final file = File(path);
      final bytes = excel.encode();
      if (bytes != null) {
        await file.writeAsBytes(bytes);
        await Share.shareXFiles([XFile(path)], text: 'Reporte de Ventas');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error exportando Excel: $e')));
    }
  }

  Future<void> _exportPdf() async {
    try {
      final sales = await _fetchSalesForExport();
      if (sales.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay ventas en ese rango')));
        return;
      }

      final pdf = pw.Document();
      final fromStr = DateFormat('dd/MM/yyyy').format(_exportFrom!);
      final toStr = DateFormat('dd/MM/yyyy').format(_exportTo!);

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (ctx) => [
            pw.Header(level: 0, text: 'Reporte de Ventas'),
            pw.Paragraph(text: 'Período: $fromStr - $toStr'),
            pw.SizedBox(height: 10),
            pw.TableHelper.fromTextArray(
              headers: ['#', 'Fecha', 'Productos', 'Total (S/)', 'Método'],
              data: List.generate(sales.length, (i) {
                final s = sales[i];
                String fecha = '';
                try { fecha = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(s['fecha']).toLocal()); } catch (_) { fecha = s['fecha']?.toString() ?? ''; }
                
                final details = s['detalle_ventas'] as List? ?? [];
                final productNames = details.map((d) => d['products']?['name'] ?? '').join(', ');
                
                return ['${i + 1}', fecha, productNames, (s['total'] as num).toStringAsFixed(2), s['metodo_pago'] ?? ''];
              }),
            ),
            pw.SizedBox(height: 20),
            pw.Paragraph(text: 'Total General: S/ ${sales.fold<double>(0, (sum, s) => sum + (s['total'] as num).toDouble()).toStringAsFixed(2)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          ],
        ),
      );

      final dir = await getApplicationDocumentsDirectory();
      final path = '${dir.path}/reporte_ventas_${DateFormat('yyyyMMdd').format(_exportFrom!)}_${DateFormat('yyyyMMdd').format(_exportTo!)}.pdf';
      final file = File(path);
      await file.writeAsBytes(await pdf.save());
      await Share.shareXFiles([XFile(path)], text: 'Reporte de Ventas PDF');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error exportando PDF: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Dashboard', style: TextStyle(fontSize: 18)),
            if (AuthService().currentEmpresaNombre != null)
              Text(
                AuthService().currentEmpresaNombre!,
                style: const TextStyle(fontSize: 12, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
              ),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadDashboard),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await AuthService().signOut();
              if (mounted) context.go('/login');
            },
            tooltip: 'Cerrar Sesión',
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/Login.png',
                    height: 120,
                  ).animate().shimmer(duration: 2.seconds),
                  const SizedBox(height: 32),
                  const CircularProgressIndicator(color: AppTheme.accentGreen),
                  const SizedBox(height: 16),
                  const Text('Cargando dashboard...'),
                ],
              ),
            )
          : _error != null
              ? Center(child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 48),
                    const SizedBox(height: 12),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center)),
                    const SizedBox(height: 12),
                    ElevatedButton(onPressed: _loadDashboard, child: const Text('Reintentar')),
                  ],
                ))
              : RefreshIndicator(
                  onRefresh: _loadDashboard,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStatsGrid(),
                        const SizedBox(height: 24),

                        // --- Gráfico anual ---
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Ventas Anuales', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                            DropdownButton<int>(
                              value: _selectedYear,
                              items: List.generate(5, (i) {
                                final y = DateTime.now().year - i;
                                return DropdownMenuItem(value: y, child: Text('$y'));
                              }),
                              onChanged: (y) {
                                if (y != null) {
                                  setState(() => _selectedYear = y);
                                  _loadYearlyChart().then((_) => setState(() {}));
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildSalesChart(),
                        const SizedBox(height: 24),

                        // --- Exportar ---
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.file_download),
                            label: const Text('Exportar Reporte (Excel / PDF)'),
                            onPressed: _showExportDialog,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.all(14),
                              foregroundColor: AppTheme.accentGreen,
                              side: const BorderSide(color: AppTheme.accentGreen),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        // --- Ventas recientes ---
                        const Text('Ventas Recientes', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        _buildSalesTable(),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildStatsGrid() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: [
        _buildStatCard('Ventas del Mes', 'S/ ${_ventasMes.toStringAsFixed(2)}', Icons.trending_up_rounded, AppTheme.accentGreen, null),
        _buildStatCard('Total Productos', '$_totalProductos', Icons.inventory_2_rounded, AppTheme.accentBlue, () {
          final nav = context.findAncestorStateOfType<MainNavigationScreenState>();
          nav?.changeTab(3);
        }),
        _buildStatCard('Stock Bajo', '$_stockBajo', Icons.warning_amber_rounded, AppTheme.accentOrange, _showLowStockProducts),
        _buildStatCard('Ventas Recientes', '${_ventasRecientes.length}', Icons.receipt_long_rounded, const Color(0xFFB27FFA), null),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(width: 8),
                Flexible(child: Text(title, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
              ],
            ),
            const SizedBox(height: 8),
            Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildSalesChart() {
    final maxY = _ventasMensuales.reduce((a, b) => a > b ? a : b);
    final chartMaxY = maxY == 0 ? 100.0 : maxY * 1.2;

    return Container(
      height: 220,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade700),
      ),
      child: BarChart(
        BarChartData(
          maxY: chartMaxY,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              tooltipBorderRadius: BorderRadius.circular(8),
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                return BarTooltipItem('S/ ${rod.toY.toStringAsFixed(2)}', const TextStyle(color: Colors.white, fontWeight: FontWeight.bold));
              },
            ),
          ),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (value, meta) {
              final idx = value.toInt();
              if (idx >= 0 && idx < 12) {
                return Padding(padding: const EdgeInsets.only(top: 8), child: Text(_monthLabels[idx], style: const TextStyle(fontSize: 10, color: Colors.grey)));
              }
              return const SizedBox.shrink();
            })),
            leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 50, getTitlesWidget: (value, meta) {
              return Text('S/${value.toInt()}', style: const TextStyle(fontSize: 9, color: Colors.grey));
            })),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: chartMaxY / 4, getDrawingHorizontalLine: (value) => FlLine(color: Colors.grey.shade800, strokeWidth: 1)),
          barGroups: List.generate(12, (idx) {
            return BarChartGroupData(x: idx, barRods: [
              BarChartRodData(
                toY: _ventasMensuales[idx],
                color: AppTheme.accentGreen,
                width: 16,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                backDrawRodData: BackgroundBarChartRodData(show: true, toY: chartMaxY, color: Colors.grey.shade900),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _buildSalesTable() {
    if (_ventasRecientes.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade700)),
        child: const Center(child: Text('No hay ventas registradas', style: TextStyle(color: Colors.grey))),
      );
    }

    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade700)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columnSpacing: 20,
            headingRowColor: WidgetStateProperty.all(AppTheme.accentGreen.withValues(alpha: 0.12)),
            columns: const [
              DataColumn(label: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Fecha', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Total', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Pago', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Ver', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: List.generate(_ventasRecientes.length, (idx) {
              final v = _ventasRecientes[idx];
              String fecha = '';
              try { fecha = DateFormat('dd/MM HH:mm').format(DateTime.parse(v['fecha']).toLocal()); } catch (_) { fecha = v['fecha']?.toString() ?? ''; }

              return DataRow(cells: [
                DataCell(Text('${idx + 1}')),
                DataCell(Text(fecha, style: const TextStyle(fontSize: 12))),
                DataCell(Text('S/ ${(v['total'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green))),
                DataCell(Text(v['metodo_pago'] ?? '-', style: const TextStyle(fontSize: 12))),
                DataCell(IconButton(
                  icon: const Icon(Icons.visibility, color: AppTheme.accentGreen, size: 20),
                  onPressed: () => _showSaleDetailModal(v),
                )),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}



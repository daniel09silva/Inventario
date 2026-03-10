import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../widgets/sidebar.dart';
import '../../widgets/stat_card.dart';
import 'package:intl/intl.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _client = Supabase.instance.client;
  bool _isLoading = true;
  
  int _totalProducts = 0;
  int _lowStockCount = 0;
  int _inTransactionsToday = 0;
  int _outTransactionsToday = 0;
  
  List<dynamic> _recentTransactions = [];
  List<dynamic> _criticalProducts = [];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      // Total de productos
      final productsResponse = await _client.from('products').select('id');
      _totalProducts = productsResponse.length;

      // Productos con stock bajo (< 5)
      final lowStockResponse = await _client
          .from('products')
          .select()
          .lt('stock_quantity', 5)
          .order('stock_quantity');
      _criticalProducts = lowStockResponse;
      _lowStockCount = _criticalProducts.length;

      // Transacciones de hoy
      final today = DateTime.now();
      final startOfDay = DateTime(today.year, today.month, today.day).toIso8601String();
      
      final todayTx = await _client
          .from('inventory_transactions')
          .select('*, products(name), profiles(email)')
          .gte('transaction_date', startOfDay)
          .order('transaction_date', ascending: false);
      
      _recentTransactions = todayTx.take(10).toList();
      _inTransactionsToday = todayTx.where((tx) => tx['transaction_type'] == 'IN').length;
      _outTransactionsToday = todayTx.where((tx) => tx['transaction_type'] == 'OUT').length;

    } catch (e) {
      debugPrint('Error loading dashboard: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar datos del dashboard: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppSidebar(),
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDashboardData,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboardData,
        color: AppTheme.accentGreen,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Resumen del día', style: TextStyle(
                      color: AppTheme.textSecondary, fontSize: 12, 
                      fontWeight: FontWeight.w600, letterSpacing: 1.2
                    )),
                    const SizedBox(height: 12),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.15, // Aumentado el margen vertical (menor ratio = mayor altura)
                      children: [
                        StatCard(
                          icon: Icons.inventory_2_rounded,
                          iconBg: const Color(0xFF1A3A5C),
                          iconColor: const Color(0xFF4ECDC4),
                          title: 'Total Productos',
                          value: _totalProducts.toString(),
                        ),
                        StatCard(
                          icon: Icons.warning_amber_rounded,
                          iconBg: const Color(0xFF3D1515),
                          iconColor: const Color(0xFFFF6B6B),
                          title: 'Stock Crítico',
                          value: _lowStockCount.toString(),
                        ),
                        StatCard(
                          icon: Icons.arrow_downward_rounded,
                          iconBg: const Color(0xFF0D2818),
                          iconColor: const Color(0xFF00D4AA),
                          title: 'Entradas Hoy',
                          value: _inTransactionsToday.toString(),
                        ),
                        StatCard(
                          icon: Icons.arrow_upward_rounded,
                          iconBg: const Color(0xFF2D1B00),
                          iconColor: const Color(0xFFFFBE76),
                          title: 'Salidas Hoy',
                          value: _outTransactionsToday.toString(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Últimos Movimientos', style: TextStyle(
                          color: AppTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.w700
                        )),
                        TextButton(
                          onPressed: () => context.go('/transactions'),
                          child: const Text('Ver todos', style: TextStyle(color: AppTheme.accentGreen, fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_recentTransactions.isEmpty)
                      _buildEmptyState(icon: Icons.receipt_long_rounded, text: 'No hay movimientos hoy', color: AppTheme.textSecondary)
                    else
                      ..._recentTransactions.map((m) => _buildMovimientoTile(m)),
                    
                    const SizedBox(height: 24),
                    const Text('Stock Crítico', style: TextStyle(
                      color: AppTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.w700
                    )),
                    const SizedBox(height: 8),
                    _criticalProducts.isEmpty
                      ? _buildEmptyState(
                          icon: Icons.check_circle_outline,
                          text: 'Todo el stock está saludable',
                          color: AppTheme.accentGreen,
                        )
                      : Column(children: _criticalProducts.map((p) => _buildProductoCriticoTile(p)).toList()),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildEmptyState({required IconData icon, required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(icon, color: color.withOpacity(0.5), size: 48),
            const SizedBox(height: 12),
            Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _buildMovimientoTile(dynamic tx) {
    final isOut = tx['transaction_type'] == 'OUT';
    final date = DateTime.parse(tx['transaction_date']).toLocal();
    final timeStr = DateFormat('HH:mm').format(date);
    final notes = tx['notes'] ?? '';
    final userEmail = tx['profiles'] != null ? tx['profiles']['email'] : 'Desconocido';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: isOut ? AppTheme.tagSalida : AppTheme.tagEntrada,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isOut ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
              color: isOut ? AppTheme.tagSalidaText : AppTheme.tagEntradaText,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx['products']?['name'] ?? 'Desconocido', style: const TextStyle(
                  color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w600
                )),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(timeStr, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Por: $userEmail', 
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 10, fontStyle: FontStyle.italic),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (notes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(notes, style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 11,
                    ), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isOut ? '-' : '+'}${tx['quantity']}',
            style: TextStyle(
              color: isOut ? AppTheme.tagSalidaText : AppTheme.tagEntradaText,
              fontSize: 16, fontWeight: FontWeight.w800
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductoCriticoTile(dynamic product) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: AppTheme.tagSalida,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: AppTheme.tagSalidaText,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product['name'], style: const TextStyle(
                  color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w600
                )),
                const SizedBox(height: 2),
                Text('\$${product['price']}', style: const TextStyle(
                  color: AppTheme.textSecondary, fontSize: 11
                )),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text('Stock', style: TextStyle(color: AppTheme.textSecondary, fontSize: 10)),
              Text(
                '${product['stock_quantity']}',
                style: const TextStyle(
                  color: AppTheme.tagSalidaText,
                  fontSize: 16, fontWeight: FontWeight.w800
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

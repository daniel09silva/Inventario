import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../models/inventory_transaction.dart';
import '../../repositories/transaction_repository.dart';
import '../../widgets/sidebar.dart';

enum SalesFilter {
  day,
  week,
  month
}

class SalesFlowScreen extends StatefulWidget {
  const SalesFlowScreen({super.key});

  @override
  State<SalesFlowScreen> createState() => _SalesFlowScreenState();
}

class _SalesFlowScreenState extends State<SalesFlowScreen> {
  final _repository = TransactionRepository();
  bool _isLoading = true;
  List<InventoryTransaction> _sales = [];
  SalesFilter _selectedFilter = SalesFilter.month;

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  Future<void> _loadSales() async {
    setState(() => _isLoading = true);
    try {
      final now = DateTime.now();
      DateTime startDate;
      DateTime endDate = now;

      switch (_selectedFilter) {
        case SalesFilter.day:
          startDate = DateTime(now.year, now.month, now.day);
          break;
        case SalesFilter.week:
          // Start of the week (Monday)
          startDate = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
          break;
        case SalesFilter.month:
          startDate = DateTime(now.year, now.month, 1);
          break;
      }

      final sales = await _repository.getSales(startDate, endDate);
      if (mounted) {
        setState(() {
          _sales = sales;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar ventas: $e')),
        );
      }
    }
  }

  double get _totalSalesAmount {
    return _sales.fold(0.0, (sum, tx) {
      final price = tx.product?.price ?? 0.0;
      return sum + (price * tx.quantity);
    });
  }

  int get _totalItemsSold {
    return _sales.fold(0, (sum, tx) => sum + tx.quantity);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flujo de Ventas'),
        backgroundColor: AppTheme.surfaceColor,
      ),
      drawer: const AppSidebar(),
      body: Column(
        children: [
          _buildFilterTabs(),
          if (!_isLoading) _buildSummaryCards(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor))
                : _sales.isEmpty
                    ? const Center(
                        child: Text(
                          'No hay ventas en este periodo',
                          style: TextStyle(color: AppTheme.textSecondaryColor, fontSize: 16),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _sales.length,
                        itemBuilder: (context, index) {
                          final tx = _sales[index];
                          final product = tx.product;
                          final price = product?.price ?? 0.0;
                          final total = price * tx.quantity;
                          
                          final dateLocal = tx.transactionDate.toLocal();
                          final formattedDate = '${dateLocal.day.toString().padLeft(2, '0')}/${dateLocal.month.toString().padLeft(2, '0')}/${dateLocal.year} ${dateLocal.hour.toString().padLeft(2, '0')}:${dateLocal.minute.toString().padLeft(2, '0')}';

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            color: AppTheme.surfaceColor,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.accentBlue.withOpacity(0.2),
                                child: const Icon(Icons.shopping_cart_checkout, color: AppTheme.accentBlue),
                              ),
                              title: Text(
                                product?.name ?? 'Producto Desconocido',
                                style: const TextStyle(
                                  color: AppTheme.textPrimaryColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(
                                    'Cantidad: ${tx.quantity}  |  Precio uni: \$${price.toStringAsFixed(2)}',
                                    style: const TextStyle(color: AppTheme.textSecondaryColor, fontSize: 13),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formattedDate,
                                    style: const TextStyle(color: AppTheme.textSecondaryColor, fontSize: 12),
                                  ),
                                  if (tx.userEmail != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Por: ${tx.userEmail}',
                                      style: const TextStyle(color: AppTheme.textSecondaryColor, fontSize: 12, fontStyle: FontStyle.italic),
                                    ),
                                  ]
                                ],
                              ),
                              trailing: Text(
                                '\$${total.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: AppTheme.primaryColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              isThreeLine: true,
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTabs() {
    return Container(
      padding: const EdgeInsets.all(16),
      color: AppTheme.backgroundColor,
      child: SegmentedButton<SalesFilter>(
        segments: const [
          ButtonSegment(
            value: SalesFilter.day,
            label: Text('Hoy'),
            icon: Icon(Icons.calendar_today, size: 18),
          ),
          ButtonSegment(
            value: SalesFilter.week,
            label: Text('Semana'),
            icon: Icon(Icons.view_week, size: 18),
          ),
          ButtonSegment(
            value: SalesFilter.month,
            label: Text('Mes'),
            icon: Icon(Icons.calendar_month, size: 18),
          ),
        ],
        selected: {_selectedFilter},
        onSelectionChanged: (Set<SalesFilter> newSelection) {
          setState(() {
            _selectedFilter = newSelection.first;
          });
          _loadSales();
        },
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppTheme.primaryColor.withOpacity(0.2);
            }
            return AppTheme.surfaceColor;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppTheme.primaryColor;
            }
            return AppTheme.textSecondaryColor;
          }),
        ),
      ),
    );
  }

  Widget _buildSummaryCards() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: _SummaryCard(
              title: 'Total Vendido',
              value: '\$${_totalSalesAmount.toStringAsFixed(2)}',
              icon: Icons.attach_money,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _SummaryCard(
              title: 'Artículos',
              value: _totalItemsSold.toString(),
              icon: Icons.shopping_bag_outlined,
              color: AppTheme.accentOrange,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: AppTheme.textSecondaryColor,
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.textPrimaryColor,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

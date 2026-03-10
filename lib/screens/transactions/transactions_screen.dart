import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../models/inventory_transaction.dart';
import '../../repositories/transaction_repository.dart';
import '../../widgets/sidebar.dart';
import '../../widgets/sidebar.dart';
import '../../core/theme.dart';
import 'package:intl/intl.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final TransactionRepository _repository = TransactionRepository();
  List<InventoryTransaction> _transactions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    setState(() => _isLoading = true);
    try {
      _transactions = await _repository.getAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.2),
        Icon(Icons.receipt_long_rounded, color: AppTheme.textSecondary.withOpacity(0.5), size: 64),
        const SizedBox(height: 16),
        const Center(
          child: Text('No hay movimientos registrados', 
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 16, fontWeight: FontWeight.w500)
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppSidebar(),
      appBar: AppBar(
        title: const Text('Movimientos'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadTransactions),
          const SizedBox(width: 16),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await context.push('/transactions/add');
          if (result == true) {
            _loadTransactions();
          }
        },
        tooltip: 'Registrar Movimiento',
        child: const Icon(Icons.add),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadTransactions,
              color: AppTheme.accentGreen,
              child: _transactions.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: _transactions.length,
                      itemBuilder: (context, index) {
                        final tx = _transactions[index];
                        final isOut = tx.transactionType == 'OUT';
                        final dateStr = DateFormat('dd/MM/yyyy HH:mm').format(tx.transactionDate.toLocal());

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.bgCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppTheme.borderColor),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44, height: 44,
                                decoration: BoxDecoration(
                                  color: isOut ? AppTheme.tagSalida : AppTheme.tagEntrada,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  isOut ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                                  color: isOut ? AppTheme.tagSalidaText : AppTheme.tagEntradaText,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(tx.product?.name ?? 'Desconocido', style: const TextStyle(
                                      color: AppTheme.textPrimary, fontSize: 15, fontWeight: FontWeight.w700
                                    )),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text(dateStr, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Por: ${tx.userEmail ?? 'Desconocido'}', 
                                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11, fontStyle: FontStyle.italic),
                                            maxLines: 1, overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (tx.notes != null && tx.notes!.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(tx.notes!, style: const TextStyle(
                                          color: AppTheme.textSecondary, fontSize: 12,
                                        ), maxLines: 2, overflow: TextOverflow.ellipsis),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${isOut ? '-' : '+'}${tx.quantity}',
                                style: TextStyle(
                                  color: isOut ? AppTheme.tagSalidaText : AppTheme.tagEntradaText,
                                  fontSize: 18, fontWeight: FontWeight.w800
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}

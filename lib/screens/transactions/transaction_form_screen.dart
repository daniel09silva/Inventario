import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dropdown_search/dropdown_search.dart';
import '../../models/product.dart';
import '../../models/inventory_transaction.dart';
import '../../repositories/product_repository.dart';
import '../../repositories/transaction_repository.dart';
import '../../core/theme.dart';

class TransactionFormScreen extends StatefulWidget {
  const TransactionFormScreen({super.key});

  @override
  State<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends State<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _productRepo = ProductRepository();
  final _transactionRepo = TransactionRepository();
  
  bool _isLoading = false;
  
  // Controladores y Estado
  Product? _selectedProduct;
  List<Product> _products = [];
  String _transactionType = 'OUT'; // Default a salida (venta/uso)
  final _quantityController = TextEditingController(text: '1');
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      _products = await _productRepo.getAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar productos: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveTransaction() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedProduct == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debe seleccionar un producto'), backgroundColor: AppTheme.errorColor),
      );
      return;
    }
    
    final quantity = int.parse(_quantityController.text);
    
    // Validación de salida contra stock
    if (_transactionType == 'OUT' && quantity > _selectedProduct!.stockQuantity) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Stock insuficiente. Disponible: ${_selectedProduct!.stockQuantity}'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final tx = InventoryTransaction(
        id: '', // Supabase generará el UUID
        productId: _selectedProduct!.id,
        transactionType: _transactionType,
        quantity: quantity,
        transactionDate: DateTime.now(),
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      );

      await _transactionRepo.registerTransaction(tx);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Movimiento registrado. Stock actualizado.'), backgroundColor: AppTheme.primaryColor),
        );
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Error: $e'), backgroundColor: AppTheme.errorColor, duration: const Duration(seconds: 4)),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Registrar Movimiento'),
        leading: BackButton(onPressed: () => context.pop()),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    child: Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Detalles del Movimiento', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18)),
                              const SizedBox(height: 24),
                              
                              // Tipo de Movimiento Toggle
                              Container(
                                decoration: BoxDecoration(
                                  color: AppTheme.bgCard,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppTheme.borderColor),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => setState(() => _transactionType = 'IN'),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          margin: const EdgeInsets.all(4),
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                          decoration: BoxDecoration(
                                            color: _transactionType == 'IN' ? AppTheme.tagEntrada : Colors.transparent,
                                            borderRadius: BorderRadius.circular(9),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.arrow_downward_rounded, 
                                                color: _transactionType == 'IN' ? AppTheme.tagEntradaText : AppTheme.textSecondary, size: 16),
                                              const SizedBox(width: 6),
                                              Text('ENTRADA', style: TextStyle(
                                                color: _transactionType == 'IN' ? AppTheme.tagEntradaText : AppTheme.textSecondary,
                                                fontWeight: FontWeight.w700, fontSize: 13
                                              )),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => setState(() => _transactionType = 'OUT'),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          margin: const EdgeInsets.all(4),
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                          decoration: BoxDecoration(
                                            color: _transactionType == 'OUT' ? AppTheme.tagSalida : Colors.transparent,
                                            borderRadius: BorderRadius.circular(9),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.arrow_upward_rounded,
                                                color: _transactionType == 'OUT' ? AppTheme.tagSalidaText : AppTheme.textSecondary, size: 16),
                                              const SizedBox(width: 6),
                                              Text('SALIDA', style: TextStyle(
                                                color: _transactionType == 'OUT' ? AppTheme.tagSalidaText : AppTheme.textSecondary,
                                                fontWeight: FontWeight.w700, fontSize: 13
                                              )),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 32),
                              
                              DropdownButtonFormField<Product>(
                                decoration: const InputDecoration(
                                  labelText: "Producto *",
                                  hintText: "Seleccione un producto",
                                  prefixIcon: Icon(Icons.inventory_2_rounded, size: 20, color: AppTheme.textSecondary),
                                ),
                                dropdownColor: AppTheme.bgCardHover,
                                items: _products.map((Product p) {
                                  return DropdownMenuItem<Product>(
                                    value: p,
                                    child: Text('${p.name} (Stock: ${p.stockQuantity})', style: const TextStyle(color: AppTheme.textPrimary)),
                                  );
                                }).toList(),
                                value: _selectedProduct,
                                onChanged: (Product? data) => setState(() => _selectedProduct = data),
                              ),
                              const SizedBox(height: 24),
                              
                              TextFormField(
                                controller: _quantityController,
                                decoration: const InputDecoration(
                                  labelText: 'Cantidad *',
                                  prefixIcon: Icon(Icons.numbers_rounded, size: 20, color: AppTheme.textSecondary),
                                ),
                                keyboardType: TextInputType.number,
                                validator: (val) {
                                  if (val == null || val.isEmpty) return 'Requerido';
                                  final num = int.tryParse(val);
                                  if (num == null || num <= 0) return 'Debe ser mayor a 0';
                                  return null;
                                },
                              ),
                              const SizedBox(height: 24),
                              
                              TextFormField(
                                controller: _notesController,
                                decoration: const InputDecoration(
                                  labelText: 'Notas / Razón (Opcional)',
                                  hintText: 'Ej. Compra a proveedor, Producto dañado, Venta...',
                                ),
                                maxLines: 3,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Fixed Footer
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  decoration: const BoxDecoration(
                    color: AppTheme.bgPrimary,
                    border: Border(top: BorderSide(color: AppTheme.borderColor)),
                  ),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => context.pop(),
                              child: const Text('Cancelar'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: _saveTransaction,
                              icon: const Icon(Icons.save_rounded, size: 18),
                              label: const Text('Registrar Movimiento'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

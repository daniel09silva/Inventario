import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../models/product.dart';
import '../../repositories/product_repository.dart';
import '../../widgets/sidebar.dart';
import '../../widgets/sidebar.dart';
import '../../widgets/confirm_dialog.dart';
import '../../core/theme.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import 'dart:async';

class ProductsListScreen extends StatefulWidget {
  const ProductsListScreen({super.key});

  @override
  State<ProductsListScreen> createState() => _ProductsListScreenState();
}

class _ProductsListScreenState extends State<ProductsListScreen> {
  final ProductRepository _repository = ProductRepository();
  List<Product> _products = [];
  bool _isLoading = true;
  String _searchQuery = '';
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      if (_searchQuery.isEmpty) {
        _products = await _repository.getAll();
      } else {
        _products = await _repository.search(_searchQuery);
      }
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

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      setState(() => _searchQuery = query);
      _loadProducts();
    });
  }

  Future<void> _deleteProduct(Product product) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Eliminar Producto',
      content: '¿Estás seguro de que deseas eliminar "${product.name}"?',
    );

    if (confirmed == true && mounted) {
      setState(() => _isLoading = true);
      try {
        await _repository.delete(product.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Producto eliminado correctamente')),
          );
        }
        _loadProducts();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.errorColor),
          );
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppSidebar(),
      appBar: AppBar(
        title: const Text('Productos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadProducts,
          ),
          const SizedBox(width: 16),
        ],
      ),
      floatingActionButton: context.watch<AuthService>().isAdmin ? FloatingActionButton(
        onPressed: () async {
          final result = await context.push('/products/add');
          if (result == true) {
            _loadProducts();
          }
        },
        child: const Icon(Icons.add),
      ) : null,
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            TextField(
              decoration: const InputDecoration(
                hintText: 'Buscar por nombre o código de barras...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: _onSearchChanged,
            ),
            const SizedBox(height: 24),
            Expanded(
              child: _isLoading && _products.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _loadProducts,
                      color: AppTheme.accentGreen,
                      child: _products.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(height: MediaQuery.of(context).size.height * 0.15),
                                const Icon(Icons.inventory_2_rounded, color: AppTheme.borderColor, size: 64),
                                const SizedBox(height: 16),
                                const Center(
                                  child: Text('No hay productos registrados', 
                                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 16, fontWeight: FontWeight.w500)
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              itemCount: _products.length,
                              itemBuilder: (context, index) {
                                final p = _products[index];
                                final isLowStock = p.stockQuantity < 5;
                                
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppTheme.bgCard,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppTheme.borderColor),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      // Product Icon / Indicator
                                      Container(
                                        width: 48, height: 48,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF1A2A3A),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: const Icon(Icons.inventory_2_rounded, color: AppTheme.accentBlue, size: 24),
                                      ),
                                      const SizedBox(width: 16),
                                      // Details
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              p.name, 
                                              style: const TextStyle(color: AppTheme.textPrimary, fontSize: 15, fontWeight: FontWeight.w700),
                                              maxLines: 1, overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Text(
                                                  p.barcode ?? 'Sin código', 
                                                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)
                                                ),
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.bgCardHover,
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    p.category?.name ?? 'S/C',
                                                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 10),
                                                    maxLines: 1, overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // Price & Stock
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text('\$${p.price.toStringAsFixed(2)}', style: const TextStyle(
                                            color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w700
                                          )),
                                          const SizedBox(height: 4),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text('Stock: ', style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
                                              Text(
                                                '${p.stockQuantity}',
                                                style: TextStyle(
                                                  color: isLowStock ? AppTheme.accentRed : AppTheme.accentGreen,
                                                  fontSize: 13, fontWeight: FontWeight.w800
                                                ),
                                              ),
                                              if (isLowStock) ...[
                                                const SizedBox(width: 2),
                                                const Icon(Icons.warning_amber_rounded, color: AppTheme.accentRed, size: 12),
                                              ]
                                            ],
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 12),
                                      // Actions
                                      if (context.watch<AuthService>().isAdmin)
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            IconButton(
                                              icon: const Icon(Icons.edit_rounded, color: AppTheme.accentBlue, size: 20),
                                              onPressed: () async {
                                                await context.push('/products/edit/${p.id}');
                                                _loadProducts();
                                              },
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_rounded, color: AppTheme.accentRed, size: 20),
                                              onPressed: () => _deleteProduct(p),
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import '../widgets/barcode_scanner_dialog.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';

class VentasScreen extends StatefulWidget {
  const VentasScreen({super.key});

  @override
  State<VentasScreen> createState() => _VentasScreenState();
}

class _VentasScreenState extends State<VentasScreen> {
  final _client = Supabase.instance.client;
  final ProductRepository _repo = ProductRepository();

  List<Map<String, dynamic>> _cart = [];
  double _total = 0.0;
  String _metodoPago = 'Efectivo';

  // Búsqueda de productos
  final _searchController = TextEditingController();
  List<Product> _searchResults = [];
  bool _isSearching = false;

  void _addToCart(Product product) {
    setState(() {
      final index = _cart.indexWhere((item) => item['product'].id == product.id);
      if (index >= 0) {
        _cart[index]['quantity']++;
      } else {
        _cart.add({
          'product': product,
          'quantity': 1,
        });
      }
      _calculateTotal();
    });
  }

  void _removeFromCart(int index) {
    setState(() {
      _cart.removeAt(index);
      _calculateTotal();
    });
  }

  void _updateQuantity(int index, int newQty) {
    if (newQty <= 0) {
      _removeFromCart(index);
      return;
    }
    setState(() {
      _cart[index]['quantity'] = newQty;
      _calculateTotal();
    });
  }

  void _calculateTotal() {
    double total = 0;
    for (var item in _cart) {
      total += (item['product'] as Product).price * item['quantity'];
    }
    _total = total;
  }

  Future<void> _searchProducts(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    try {
      _searchResults = await _repo.search(query);
    } catch (e) {
      debugPrint('Error buscando: $e');
    }
    setState(() => _isSearching = false);
  }

  /// Abre la cámara para escanear código de barras y agrega el producto al carrito
  Future<void> _scanBarcode() async {
    final code = await BarcodeScannerDialog.show(context);
    if (code == null || code.isEmpty) return;

    try {
      final empresaId = AuthService().currentEmpresaId;
      final data = await _client
          .from('products')
          .select('*, categories(id, name, description)')
          .eq('barcode', code)
          .eq('empresa_id', empresaId ?? '')
          .limit(1);

      if (data.isNotEmpty) {
        final product = Product.fromJson(data.first);
        _addToCart(product);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('✅ "${product.name}" agregado al carrito')),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('❌ No se encontró producto con código: $code')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _processSale() async {
    if (_cart.isEmpty) return;

    try {
      final empresaId = AuthService().currentEmpresaId;
      final saleId = const Uuid().v4();
      
      // Registrar venta en Supabase
      await _client.from('ventas').insert({
        'id': saleId,
        'fecha': DateTime.now().toIso8601String(),
        'total': _total,
        'metodo_pago': _metodoPago,
        'synced': 1,
        'empresa_id': empresaId,
      });

      // Registrar detalles
      for (var item in _cart) {
        final product = item['product'] as Product;
        final quantity = item['quantity'] as int;

        await _client.from('detalle_ventas').insert({
          'id': const Uuid().v4(),
          'venta_id': saleId,
          'producto_id': product.id,
          'cantidad': quantity,
          'precio_unitario': product.price,
          'subtotal': product.price * quantity,
        });

        // Actualizar stock
        await _client.from('products').update({
          'stock_quantity': product.stockQuantity - quantity,
        }).eq('id', product.id).eq('empresa_id', empresaId ?? '');
      }

      setState(() {
        _cart.clear();
        _total = 0;
        _searchController.clear();
        _searchResults = [];
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Venta registrada con éxito')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al registrar venta: $e')),
        );
      }
    }
  }

  DropdownMenuItem<String> _buildPaymentItem(String label, IconData icon) {
    return DropdownMenuItem(
      value: label,
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.accentGreen),
          const SizedBox(width: 10),
          Text(label),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Punto de Venta'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner, size: 28),
            tooltip: 'Escanear código de barras',
            onPressed: _scanBarcode,
          ),
        ],
      ),
      body: Column(
        children: [
          // --- Barra de búsqueda ---
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Buscar producto por nombre o código...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _searchProducts('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: _searchProducts,
            ),
          ),

          // --- Resultados de búsqueda ---
          if (_isSearching)
            const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()),
          if (_searchResults.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 200),
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade600),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _searchResults.length,
                itemBuilder: (context, index) {
                  final product = _searchResults[index];
                  return ListTile(
                    title: Text(product.name),
                    subtitle: Text('Stock: ${product.stockQuantity} | S/ ${product.price.toStringAsFixed(2)}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.add_circle, color: Colors.green),
                      onPressed: () {
                        _addToCart(product);
                        _searchController.clear();
                        setState(() => _searchResults = []);
                      },
                    ),
                  );
                },
              ),
            ),

          // --- Carrito ---
          Expanded(
            child: _cart.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shopping_cart_outlined, size: 64, color: AppTheme.textSecondary.withValues(alpha: 0.4)),
                        const SizedBox(height: 16),
                        Text(
                          'Carrito vacío',
                          style: TextStyle(color: AppTheme.textSecondary, fontSize: 17, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Busca un producto para agregarlo',
                          style: TextStyle(color: AppTheme.textSecondary.withValues(alpha: 0.6), fontSize: 13),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    itemCount: _cart.length,
                    itemBuilder: (context, index) {
                      final item = _cart[index];
                      final product = item['product'] as Product;
                      final qty = item['quantity'] as int;
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(product.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                    const SizedBox(height: 2),
                                    Text('S/ ${product.price.toStringAsFixed(2)} c/u', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: () => _updateQuantity(index, qty - 1),
                                    borderRadius: BorderRadius.circular(20),
                                    child: const Icon(Icons.remove_circle_outline, size: 22, color: AppTheme.accentRed),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    child: Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                  ),
                                  InkWell(
                                    onTap: () => _updateQuantity(index, qty + 1),
                                    borderRadius: BorderRadius.circular(20),
                                    child: const Icon(Icons.add_circle_outline, size: 22, color: AppTheme.accentGreen),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    'S/ ${(product.price * qty).toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.accentGreen, fontSize: 14),
                                  ),
                                  const SizedBox(width: 4),
                                  InkWell(
                                    onTap: () => _removeFromCart(index),
                                    borderRadius: BorderRadius.circular(20),
                                    child: const Padding(
                                      padding: EdgeInsets.all(4),
                                      child: Icon(Icons.delete_outline, color: AppTheme.accentRed, size: 20),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // --- Footer con total y botón cobrar ---
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            decoration: BoxDecoration(
              color: AppTheme.bgCard,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              border: const Border(top: BorderSide(color: AppTheme.borderColor)),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 12, offset: Offset(0, -4))],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total:', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                    Text('S/ ${_total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppTheme.accentGreen)),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppTheme.borderColor),
                    borderRadius: BorderRadius.circular(12),
                    color: AppTheme.bgCardHover,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _metodoPago,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      items: [
                        _buildPaymentItem('Efectivo', Icons.payments_outlined),
                        _buildPaymentItem('Yape', Icons.phone_android_outlined),
                        _buildPaymentItem('Plin', Icons.smartphone_outlined),
                        _buildPaymentItem('Tarjeta', Icons.credit_card_outlined),
                      ],
                      onChanged: (val) => setState(() => _metodoPago = val!),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _cart.isEmpty ? AppTheme.bgCardHover : AppTheme.accentGreen,
                      foregroundColor: _cart.isEmpty ? AppTheme.textSecondary : Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    onPressed: _cart.isEmpty ? null : _processSale,
                    icon: const Icon(Icons.point_of_sale_rounded, size: 22),
                    label: const Text('COBRAR', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 1)),
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}

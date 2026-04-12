import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import '../widgets/barcode_scanner_dialog.dart';
import '../services/auth_service.dart';

class PedidosScreen extends StatefulWidget {
  const PedidosScreen({super.key});

  @override
  State<PedidosScreen> createState() => _PedidosScreenState();
}

class _PedidosScreenState extends State<PedidosScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final GlobalKey<_NuevoPedidoTabState> _nuevoKey = GlobalKey();
  final GlobalKey<_PedidosPendientesTabState> _pendientesKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pedidos', style: TextStyle(fontSize: 18)),
            if (AuthService().currentEmpresaNombre != null)
              Text(
                AuthService().currentEmpresaNombre!,
                style: const TextStyle(fontSize: 12, color: Colors.blueAccent, fontWeight: FontWeight.bold),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              if (_tabController.index == 0) {
                // Not much to refresh in taking an order unless resetting
                _nuevoKey.currentState?.reset();
              } else {
                _pendientesKey.currentState?.loadPendientes();
              }
            },
            tooltip: 'Refrescar',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.blueAccent,
          tabs: const [
            Tab(icon: Icon(Icons.add_shopping_cart, size: 20), text: 'Nuevo Pedido'),
            Tab(icon: Icon(Icons.pending_actions, size: 20), text: 'Pendientes'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _NuevoPedidoTab(key: _nuevoKey),
          _PedidosPendientesTab(key: _pendientesKey),
        ],
      ),
    );
  }
}

// ============================================
// TAB 1: NUEVO PEDIDO (Similar a Ventas)
// ============================================
class _NuevoPedidoTab extends StatefulWidget {
  const _NuevoPedidoTab({super.key});

  @override
  State<_NuevoPedidoTab> createState() => _NuevoPedidoTabState();
}

class _NuevoPedidoTabState extends State<_NuevoPedidoTab> {
  final _client = Supabase.instance.client;
  final ProductRepository _repo = ProductRepository();

  List<Map<String, dynamic>> _cart = [];
  double _total = 0.0;
  final _searchController = TextEditingController();
  List<Product> _searchResults = [];
  bool _isSearching = false;

  void reset() {
    setState(() {
      _cart.clear();
      _total = 0.0;
      _searchController.clear();
      _searchResults.clear();
    });
  }

  void _addToCart(Product product) {
    setState(() {
      final index = _cart.indexWhere((item) => item['product'].id == product.id);
      if (index >= 0) {
        _cart[index]['quantity']++;
      } else {
        _cart.add({'product': product, 'quantity': 1});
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
            SnackBar(content: Text('✅ "${product.name}" agregado')),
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _processPedido() async {
    if (_cart.isEmpty) return;

    try {
      final empresaId = AuthService().currentEmpresaId;
      final saleId = const Uuid().v4();
      
      // Registrar pedido con estado PENDIENTE y sin método de pago (usamos un valor default temporal)
      await _client.from('ventas').insert({
        'id': saleId,
        'fecha': DateTime.now().toIso8601String(),
        'total': _total,
        'metodo_pago': 'Pendiente', // No puede ser null según la base de datos
        'estado': 'PENDIENTE',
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

        // Actualizar stock (se descuenta desde que se hace el pedido)
        await _client.from('products').update({
          'stock_quantity': product.stockQuantity - quantity,
        }).eq('id', product.id).eq('empresa_id', empresaId ?? '');
      }

      reset();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Pedido guardado como PENDIENTE')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al procesar: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Buscar o escanear...',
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
                  ),
                  onChanged: _searchProducts,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.qr_code_scanner, size: 28),
                onPressed: _scanBarcode,
                color: Theme.of(context).primaryColor,
              ),
            ],
          ),
        ),

        if (_isSearching) const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator()),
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
                    icon: const Icon(Icons.add_circle, color: Colors.blueAccent),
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

        Expanded(
          child: _cart.isEmpty
              ? const Center(child: Text('Ningún producto en el pedido', style: TextStyle(color: Colors.grey)))
              : ListView.builder(
                  itemCount: _cart.length,
                  itemBuilder: (context, index) {
                    final item = _cart[index];
                    final product = item['product'] as Product;
                    final qty = item['quantity'] as int;
                    return ListTile(
                      title: Text(product.name),
                      subtitle: Text('S/ ${product.price.toStringAsFixed(2)} x $qty'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () => _updateQuantity(index, qty - 1),
                          ),
                          Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () => _updateQuantity(index, qty + 1),
                          ),
                          const SizedBox(width: 8),
                          Text('S/ ${(product.price * qty).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _removeFromCart(index),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),

        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total:', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  Text('S/ ${_total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.blueAccent)),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _cart.isEmpty ? null : _processPedido,
                  child: const Text('GUARDAR PEDIDO', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        )
      ],
    );
  }
}

// ============================================
// TAB 2: PEDIDOS PENDIENTES
// ============================================
class _PedidosPendientesTab extends StatefulWidget {
  const _PedidosPendientesTab({super.key});

  @override
  State<_PedidosPendientesTab> createState() => _PedidosPendientesTabState();
}

class _PedidosPendientesTabState extends State<_PedidosPendientesTab> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _pendientes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    loadPendientes();
  }

  Future<void> loadPendientes() async {
    setState(() => _isLoading = true);
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) return;
      
      final data = await _client.from('ventas')
          .select('*, detalle_ventas(*, products(name))')
          .eq('empresa_id', empresaId)
          .eq('estado', 'PENDIENTE')
          .order('fecha', ascending: false);

      if (mounted) {
        setState(() {
          _pendientes = List<Map<String, dynamic>>.from(data);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showCobrarDialog(Map<String, dynamic> pedido) {
    String metodoPagoSeleccionado = 'Efectivo';
    
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: const Text('Cobrar Pedido'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Total a cobrar: S/ ${(pedido['total'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 20),
              const Text('Método de pago:'),
              DropdownButton<String>(
                value: metodoPagoSeleccionado,
                isExpanded: true,
                items: ['Efectivo', 'Yape', 'Plin', 'Tarjeta'].map((m) {
                  return DropdownMenuItem(value: m, child: Text(m));
                }).toList(),
                onChanged: (val) {
                  setStateDialog(() => metodoPagoSeleccionado = val!);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await _cobrarPedido(pedido['id'], metodoPagoSeleccionado);
              },
              child: const Text('Confirmar Pago'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cobrarPedido(String id, String metodoPago) async {
    try {
      await _client.from('ventas').update({
        'estado': 'PAGADO',
        'metodo_pago': metodoPago,
      }).eq('id', id);

      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ Pedido cobrado exitosamente')));
      loadPendientes();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al cobrar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_pendientes.isEmpty) return const Center(child: Text('No hay pedidos pendientes.', style: TextStyle(color: Colors.grey, fontSize: 16)));

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _pendientes.length,
      itemBuilder: (context, index) {
        final p = _pendientes[index];
        final idCorto = p['id'].toString().substring(0, 8);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: ExpansionTile(
            title: Text('Pedido #$idCorto', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('S/ ${(p['total'] as num).toStringAsFixed(2)} - PENDIENTE', style: const TextStyle(color: Colors.orange)),
            children: [
              ...((p['detalle_ventas'] as List? ?? []).map((d) {
                return ListTile(
                  dense: true,
                  title: Text(d['products']?['name'] ?? 'Producto'),
                  subtitle: Text('${d['cantidad']} x S/ ${(d['precio_unitario'] as num).toStringAsFixed(2)}'),
                  trailing: Text('S/ ${(d['subtotal'] as num).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                );
              })),
              Container(
                color: isDark ? Colors.grey[900] : Colors.grey[100],
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.payment),
                      label: const Text('Cobrar Pedido'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                      onPressed: () => _showCobrarDialog(p),
                    ),
                  ],
                ),
              )
            ],
          ),
        );
      },
    );
  }
}

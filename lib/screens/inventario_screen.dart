import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import '../widgets/barcode_scanner_dialog.dart';
import '../services/auth_service.dart';

class InventarioScreen extends StatefulWidget {
  const InventarioScreen({super.key});

  @override
  State<InventarioScreen> createState() => _InventarioScreenState();
}

class _InventarioScreenState extends State<InventarioScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final GlobalKey<_CategoriasTabState> _categoriasKey = GlobalKey();
  final GlobalKey<_StockTabState> _stockKey = GlobalKey();
  final GlobalKey<_AgregarStockTabState> _agregarKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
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
            const Text('Inventario', style: TextStyle(fontSize: 18)),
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
                _categoriasKey.currentState?._loadCategories();
              } else if (_tabController.index == 1) {
                _stockKey.currentState?._loadData();
              } else if (_tabController.index == 2) {
                _agregarKey.currentState?._loadCategories();
              }
            },
            tooltip: 'Refrescar Tab Actual',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.greenAccent,
          tabs: const [
            Tab(icon: Icon(Icons.category, size: 20), text: 'Categorías'),
            Tab(icon: Icon(Icons.inventory_2, size: 20), text: 'Stock'),
            Tab(icon: Icon(Icons.add_box, size: 20), text: 'Agregar'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _CategoriasTab(key: _categoriasKey),
          _StockTab(key: _stockKey),
          _AgregarStockTab(key: _agregarKey),
        ],
      ),
    );
  }
}

// ===========================
// TAB 1: CATEGORÍAS
// ===========================
class _CategoriasTab extends StatefulWidget {
  const _CategoriasTab({super.key});
  @override
  State<_CategoriasTab> createState() => _CategoriasTabState();
}

class _CategoriasTabState extends State<_CategoriasTab> with AutomaticKeepAliveClientMixin {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _allCategories = [];
  List<Map<String, dynamic>> _filteredCategories = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }
      
      final data = await _client.from('categories')
          .select()
          .eq('empresa_id', empresaId)
          .order('name');
      _allCategories = List<Map<String, dynamic>>.from(data);
      _filterCategories();
    } catch (e) {
      debugPrint('Error categorías: $e');
    }
    if (mounted) setState(() => _isLoading = false);
  }

  void _filterCategories() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredCategories = _allCategories
          .where((c) => (c['name'] ?? '').toString().toLowerCase().contains(query))
          .toList();
    });
  }

  void _showCategoryForm([Map<String, dynamic>? category]) {
    final nameCtrl = TextEditingController(text: category?['name'] ?? '');
    final descCtrl = TextEditingController(text: category?['description'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(category == null ? 'Nueva Categoría' : 'Editar Categoría'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre *')),
            const SizedBox(height: 8),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Descripción')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              try {
                final empresaId = AuthService().currentEmpresaId;
                if (category == null) {
                  await _client.from('categories').insert({
                    'name': name, 
                    'description': descCtrl.text.trim(),
                    'empresa_id': empresaId,
                  });
                } else {
                  await _client.from('categories').update({
                    'name': name, 
                    'description': descCtrl.text.trim()
                  }).eq('id', category['id']).eq('empresa_id', empresaId ?? '');
                }
                if (mounted) Navigator.pop(ctx);
                _loadCategories();
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: 'fab_cat',
        onPressed: () => _showCategoryForm(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Buscar categoría...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
              onChanged: (_) => _filterCategories(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredCategories.isEmpty
                    ? const Center(child: Text('No hay categorías', style: TextStyle(color: Colors.grey, fontSize: 16)))
                    : RefreshIndicator(
                        onRefresh: _loadCategories,
                        child: ListView.builder(
                          itemCount: _filteredCategories.length,
                          itemBuilder: (context, index) {
                            final cat = _filteredCategories[index];
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              child: ListTile(
                                leading: const CircleAvatar(child: Icon(Icons.category)),
                                title: Text(cat['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(cat['description'] ?? ''),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(icon: const Icon(Icons.edit, size: 20), onPressed: () => _showCategoryForm(cat)),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                      onPressed: () async {
                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('Eliminar Categoría'),
                                            content: const Text('¿Estás seguro de eliminar esta categoría?'),
                                            actions: [
                                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
                                              TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sí, Eliminar')),
                                            ],
                                          ),
                                        );
                                        if (confirm == true) {
                                          try {
                                            final empresaId = AuthService().currentEmpresaId;
                                            await _client.from('categories').delete()
                                                .eq('id', cat['id'])
                                                .eq('empresa_id', empresaId ?? '');
                                            _loadCategories();
                                          } catch (e) {
                                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                                          }
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

// ===========================
// TAB 2: STOCK ACTUAL
// ===========================
class _StockTab extends StatefulWidget {
  const _StockTab({super.key});
  @override
  State<_StockTab> createState() => _StockTabState();
}

class _StockTabState extends State<_StockTab> with AutomaticKeepAliveClientMixin {
  final ProductRepository _repo = ProductRepository();
  final _client = Supabase.instance.client;
  List<Product> _allProducts = [];
  List<Product> _filteredProducts = [];
  List<Map<String, dynamic>> _categories = [];
  bool _isLoading = true;
  String? _error;
  final TextEditingController _searchController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }
      
      final prods = await _repo.getAll();
      final cats = await _client.from('categories')
          .select()
          .eq('empresa_id', empresaId)
          .order('name');
      _allProducts = prods;
      _categories = List<Map<String, dynamic>>.from(cats);
      _filterProducts();
    } catch (e) {
      debugPrint('Error stock: $e');
      if (mounted) setState(() => _error = 'Error al cargar productos: $e');
    }
    if (mounted) setState(() => _isLoading = false);
  }

  void _filterProducts() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredProducts = _allProducts.where((p) {
        final name = p.name.toLowerCase();
        final barcode = (p.barcode ?? '').toLowerCase();
        return name.contains(query) || barcode.contains(query);
      }).toList();
    });
  }

  void _showEditProductForm(Product product) {
    final nameCtrl = TextEditingController(text: product.name);
    final barcodeCtrl = TextEditingController(text: product.barcode);
    final priceCtrl = TextEditingController(text: product.price.toString());
    final stockCtrl = TextEditingController(text: product.stockQuantity.toString());
    String? selectedCatId = product.categoryId;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Editar Producto'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre *')),
                TextField(controller: barcodeCtrl, decoration: const InputDecoration(labelText: 'Código de Barras')),
                TextField(controller: priceCtrl, decoration: const InputDecoration(labelText: 'Precio (S/)'), keyboardType: TextInputType.number),
                TextField(controller: stockCtrl, decoration: const InputDecoration(labelText: 'Stock Actual'), keyboardType: TextInputType.number),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedCatId,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Sin categoría')),
                    ..._categories.map((c) => DropdownMenuItem(value: c['id'].toString(), child: Text(c['name'] ?? ''))),
                  ],
                  onChanged: (val) => setDialogState(() => selectedCatId = val),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final price = double.tryParse(priceCtrl.text) ?? 0.0;
                final stock = int.tryParse(stockCtrl.text) ?? 0;
                if (name.isEmpty) return;

                try {
                  final empresaId = AuthService().currentEmpresaId;
                  await _client.from('products').update({
                    'name': name,
                    'barcode': barcodeCtrl.text.trim().isEmpty ? null : barcodeCtrl.text.trim(),
                    'price': price,
                    'stock_quantity': stock,
                    'category_id': selectedCatId,
                  }).eq('id', product.id).eq('empresa_id', empresaId ?? '');

                  if (mounted) Navigator.pop(ctx);
                  _loadData();
                } catch (e) {
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteProduct(Product product) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar Producto'),
        content: Text('¿Estás seguro de eliminar "${product.name}"? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sí, Eliminar')),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _repo.delete(product.id);
        _loadData();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 48),
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _loadData, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Buscar nombre o código...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
            ),
            onChanged: (_) => _filterProducts(),
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredProducts.isEmpty
                  ? const Center(child: Text('No hay productos', style: TextStyle(color: Colors.grey, fontSize: 16)))
                  : RefreshIndicator(
                      onRefresh: _loadData,
                      child: ListView.builder(
                        itemCount: _filteredProducts.length,
                        itemBuilder: (context, index) {
                          final p = _filteredProducts[index];
                          final isLow = p.stockQuantity < 5;
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: ListTile(
                              leading: Container(
                                width: 42, height: 42,
                                decoration: BoxDecoration(
                                  color: isLow ? Colors.red.withValues(alpha: 0.15) : Colors.blue.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(isLow ? Icons.warning_amber : Icons.inventory_2, color: isLow ? Colors.red : Colors.blue, size: 22),
                              ),
                              title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text('SKU: ${p.barcode ?? 'N/A'} | Stock: ${p.stockQuantity}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(icon: const Icon(Icons.edit, size: 20, color: Colors.blue), onPressed: () => _showEditProductForm(p)),
                                  IconButton(icon: const Icon(Icons.delete, size: 20, color: Colors.red), onPressed: () => _deleteProduct(p)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}

// ===========================
// TAB 3: AGREGAR STOCK (Se mantiene igual, es funcional para agregar rápido)
// ===========================
class _AgregarStockTab extends StatefulWidget {
  const _AgregarStockTab({super.key});
  @override
  State<_AgregarStockTab> createState() => _AgregarStockTabState();
}

class _AgregarStockTabState extends State<_AgregarStockTab> with AutomaticKeepAliveClientMixin {
  final _client = Supabase.instance.client;

  final _barcodeController = TextEditingController();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _qtyController = TextEditingController(text: '1');
  String? _selectedCategoryId;
  List<Map<String, dynamic>> _categories = [];
  Product? _foundProduct;
  bool _isSearching = false;
  bool _isNewProduct = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _barcodeController.dispose();
    _nameController.dispose();
    _priceController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) return;
      
      final data = await _client.from('categories')
          .select()
          .eq('empresa_id', empresaId)
          .order('name');
      setState(() => _categories = List<Map<String, dynamic>>.from(data));
    } catch (_) {}
  }

  Future<void> _searchByBarcode([String? code]) async {
    final barcodeValue = code ?? _barcodeController.text.trim();
    if (barcodeValue.isEmpty) return;

    if (code != null) _barcodeController.text = barcodeValue;

    setState(() {
      _isSearching = true;
      _foundProduct = null;
      _isNewProduct = false;
    });

    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) return;
      
      final data = await _client
          .from('products')
          .select('*, categories(id, name, description)')
          .eq('barcode', barcodeValue)
          .eq('empresa_id', empresaId)
          .limit(1);

      if (data.isNotEmpty) {
        setState(() {
          _foundProduct = Product.fromJson(data.first);
          _nameController.text = _foundProduct!.name;
          _priceController.text = _foundProduct!.price.toStringAsFixed(2);
          _selectedCategoryId = _foundProduct!.categoryId;
        });
      } else {
        setState(() => _isNewProduct = true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Producto no encontrado. Puedes registrarlo abajo.')),
          );
        }
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() => _isSearching = false);
    }
  }

  Future<void> _scanBarcodeCamera() async {
    final code = await BarcodeScannerDialog.show(context);
    if (code != null && code.isNotEmpty) {
      await _searchByBarcode(code);
    }
  }

  Future<void> _saveProduct() async {
    final barcode = _barcodeController.text.trim();
    final name = _nameController.text.trim();
    final price = double.tryParse(_priceController.text) ?? 0;
    final qty = int.tryParse(_qtyController.text) ?? 0;

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('El nombre es obligatorio')));
      return;
    }
    if (qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('La cantidad debe ser mayor a 0')));
      return;
    }

    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay sesión de empresa activa.')));
        return;
      }
      
      if (_foundProduct != null) {
        final newStock = _foundProduct!.stockQuantity + qty;
        await _client.from('products').update({
          'stock_quantity': newStock,
          'category_id': _selectedCategoryId,
        }).eq('id', _foundProduct!.id).eq('empresa_id', empresaId);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ Stock actualizado: $name → $newStock unidades')),
        );
      } else {
        await _client.from('products').insert({
          'name': name,
          'barcode': barcode.isEmpty ? null : barcode,
          'price': price,
          'stock_quantity': qty,
          'category_id': _selectedCategoryId,
          'empresa_id': empresaId,
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ Producto "$name" creado con $qty unidades')),
        );
      }

      setState(() {
        _foundProduct = null;
        _isNewProduct = false;
        _barcodeController.clear();
        _nameController.clear();
        _priceController.clear();
        _qtyController.text = '1';
        _selectedCategoryId = null;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('1. Escanear o escribir código', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _barcodeController,
                  decoration: InputDecoration(
                    hintText: 'Código de barras...',
                    prefixIcon: const Icon(Icons.qr_code),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onSubmitted: (_) => _searchByBarcode(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.qr_code_scanner, size: 30, color: Colors.blueAccent),
                tooltip: 'Escanear con cámara',
                onPressed: _scanBarcodeCamera,
              ),
              const SizedBox(width: 4),
              ElevatedButton(
                onPressed: _isSearching ? null : _searchByBarcode,
                child: _isSearching
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.search),
              ),
            ],
          ),
          if (_foundProduct != null || _isNewProduct) ...[
            const SizedBox(height: 20),
            if (_foundProduct != null)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Colors.green),
                    const SizedBox(width: 8),
                    Text('Producto encontrado (Stock: ${_foundProduct!.stockQuantity})', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            if (_isNewProduct)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.orange),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.fiber_new, color: Colors.orange),
                    SizedBox(width: 8),
                    Text('Producto nuevo — completa los datos', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            const Text('2. Datos del producto', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(labelText: 'Nombre del producto *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _priceController,
              decoration: InputDecoration(labelText: 'Precio (S/)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedCategoryId,
              decoration: InputDecoration(labelText: 'Categoría', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              items: [
                const DropdownMenuItem(value: null, child: Text('Sin categoría')),
                ..._categories.map((c) => DropdownMenuItem(value: c['id'].toString(), child: Text(c['name'] ?? ''))),
              ],
              onChanged: (val) => setState(() => _selectedCategoryId = val),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _qtyController,
              decoration: InputDecoration(
                labelText: 'Cantidad a agregar *',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                icon: Icon(_foundProduct != null ? Icons.update : Icons.save),
                label: Text(
                  _foundProduct != null ? 'ACTUALIZAR STOCK' : 'GUARDAR PRODUCTO',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _foundProduct != null ? Colors.blueAccent : Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _saveProduct,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

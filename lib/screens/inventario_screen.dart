import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/product.dart';
import '../repositories/product_repository.dart';
import '../widgets/barcode_scanner_dialog.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';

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
                style: const TextStyle(fontSize: 12, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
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
      barrierColor: Colors.black54,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          bool isSaving = false;

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppTheme.borderColor),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 8)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ── Encabezado ────────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 24, 16, 20),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: AppTheme.borderColor)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.accentGreen.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.inventory_2_rounded, color: AppTheme.accentGreen, size: 22),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Editar Producto',
                                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                              Text(product.name,
                                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                                  overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded, color: AppTheme.textSecondary),
                          style: IconButton.styleFrom(
                            backgroundColor: AppTheme.bgCardHover,
                            padding: const EdgeInsets.all(6),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── Formulario ────────────────────────────────────────
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                      child: Column(
                        children: [
                          _dialogField(
                            controller: nameCtrl,
                            label: 'Nombre del producto',
                            icon: Icons.label_outline_rounded,
                          ),
                          const SizedBox(height: 14),
                          _dialogField(
                            controller: barcodeCtrl,
                            label: 'Código de Barras (SKU)',
                            icon: Icons.qr_code_rounded,
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _dialogField(
                                  controller: priceCtrl,
                                  label: 'Precio (S/)',
                                  icon: Icons.attach_money_rounded,
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _dialogField(
                                  controller: stockCtrl,
                                  label: 'Stock',
                                  icon: Icons.inventory_rounded,
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Categoría
                          DropdownButtonFormField<String>(
                            value: selectedCatId,
                            decoration: InputDecoration(
                              labelText: 'Categoría',
                              prefixIcon: const Icon(Icons.category_outlined, size: 20),
                              filled: true,
                              fillColor: AppTheme.bgCardHover,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppTheme.borderColor),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppTheme.borderColor),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppTheme.accentGreen, width: 1.5),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            ),
                            dropdownColor: AppTheme.bgCard,
                            borderRadius: BorderRadius.circular(12),
                            items: [
                              const DropdownMenuItem(value: null, child: Text('Sin categoría')),
                              ..._categories.map((c) => DropdownMenuItem(
                                    value: c['id'].toString(),
                                    child: Text(c['name'] ?? ''),
                                  )),
                            ],
                            onChanged: (val) => setDialogState(() => selectedCatId = val),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),

                  // ── Acciones ──────────────────────────────────────────
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: AppTheme.borderColor)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: const BorderSide(color: AppTheme.borderColor),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Cancelar'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: StatefulBuilder(
                            builder: (_, setSaveState) => ElevatedButton.icon(
                              onPressed: isSaving
                                  ? null
                                  : () async {
                                      final name = nameCtrl.text.trim();
                                      final price = double.tryParse(priceCtrl.text) ?? 0.0;
                                      final stock = int.tryParse(stockCtrl.text) ?? 0;
                                      if (name.isEmpty) return;

                                      setSaveState(() => isSaving = true);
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
                                        setSaveState(() => isSaving = false);
                                      }
                                    },
                              icon: isSaving
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                                  : const Icon(Icons.check_rounded, size: 18),
                              label: Text(isSaving ? 'Guardando...' : 'Guardar cambios'),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Campo de texto reutilizable para el diálogo de edición
  Widget _dialogField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
        filled: true,
        fillColor: AppTheme.bgCardHover,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.accentGreen, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
    final total   = _filteredProducts.length;
    final lowStock = _filteredProducts.where((p) => p.stockQuantity < 5).length;

    return Column(
      children: [
        // ── Buscador ────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          child: TextField(
            controller: _searchController,
            decoration: const InputDecoration(
              hintText: 'Buscar por nombre o código...',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
            ),
            onChanged: (_) => _filterProducts(),
          ),
        ),

        // ── Resumen rápido ───────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Row(
            children: [
              _summaryChip('$total productos', Icons.inventory_2_rounded, AppTheme.accentBlue),
              const SizedBox(width: 8),
              if (lowStock > 0)
                _summaryChip('$lowStock stock bajo', Icons.warning_amber_rounded, AppTheme.accentOrange),
            ],
          ),
        ),

        // ── Lista ────────────────────────────────────────────────────
        Expanded(
          child: _filteredProducts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.inventory_2_outlined, size: 56, color: AppTheme.textSecondary.withValues(alpha: 0.3)),
                      const SizedBox(height: 12),
                      const Text('Sin productos', style: TextStyle(color: AppTheme.textSecondary, fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      const Text('Agrega uno desde la pestaña "Agregar"', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                    ],
                  ),
                )
              : RefreshIndicator(
                  color: AppTheme.accentGreen,
                  onRefresh: _loadData,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                    itemCount: _filteredProducts.length,
                    itemBuilder: (context, index) {
                      final p = _filteredProducts[index];
                      final isLow  = p.stockQuantity < 5;
                      final isEmpty = p.stockQuantity == 0;

                      // Color del badge de stock
                      final stockColor = isEmpty
                          ? AppTheme.accentRed
                          : isLow
                              ? AppTheme.accentOrange
                              : AppTheme.accentGreen;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.bgCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isLow ? stockColor.withValues(alpha: 0.35) : AppTheme.borderColor,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              // Ícono producto
                              Container(
                                width: 46, height: 46,
                                decoration: BoxDecoration(
                                  color: stockColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  isEmpty ? Icons.remove_circle_outline_rounded
                                      : isLow ? Icons.warning_amber_rounded
                                      : Icons.inventory_2_rounded,
                                  color: stockColor,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Info
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.name,
                                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        // Badge SKU
                                        if (p.barcode != null && p.barcode!.isNotEmpty) ...[
                                          _infoBadge(Icons.qr_code_rounded, p.barcode!, AppTheme.textSecondary),
                                          const SizedBox(width: 6),
                                        ],
                                        // Badge precio
                                        _infoBadge(Icons.attach_money_rounded, 'S/ ${p.price.toStringAsFixed(2)}', AppTheme.accentBlue),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              // Stock badge + acciones
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  // Badge stock
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: stockColor.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: stockColor.withValues(alpha: 0.4)),
                                    ),
                                    child: Text(
                                      '${p.stockQuantity} uds',
                                      style: TextStyle(color: stockColor, fontWeight: FontWeight.w700, fontSize: 12),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  // Acciones
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _actionBtn(Icons.edit_rounded, AppTheme.accentGreen, () => _showEditProductForm(p)),
                                      const SizedBox(width: 4),
                                      _actionBtn(Icons.delete_outline_rounded, AppTheme.accentRed, () => _deleteProduct(p)),
                                    ],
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
        ),
      ],
    );
  }

  Widget _summaryChip(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _infoBadge(IconData icon, String text, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: color.withValues(alpha: 0.7)),
        const SizedBox(width: 3),
        Text(text, style: TextStyle(color: color.withValues(alpha: 0.85), fontSize: 11, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _actionBtn(IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 16, color: color),
      ),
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

  // ── Búsqueda ───────────────────────────────────────────────────────────
  final _barcodeController = TextEditingController();
  final _nameSearchController = TextEditingController();
  bool _searchByName = false; // false = código de barras, true = nombre
  bool _isSearching = false;

  // ── Datos del producto ─────────────────────────────────────────────────
  final _nameController    = TextEditingController();
  final _barcodeNewCtrl    = TextEditingController(); // solo para producto nuevo
  final _priceController   = TextEditingController();
  String? _selectedCategoryId;
  List<Map<String, dynamic>> _categories = [];
  Product? _foundProduct;
  bool _isNewProduct = false;

  // ── Modo cantidad ──────────────────────────────────────────────────────
  bool _isByBox = false;
  final _cajasController   = TextEditingController(text: '1');
  final _unidadesController = TextEditingController(text: '1');
  final _qtyController     = TextEditingController(text: '1');

  // ── Sugerencias de búsqueda por nombre ────────────────────────────────
  List<Product> _suggestions = [];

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
    _nameSearchController.dispose();
    _nameController.dispose();
    _barcodeNewCtrl.dispose();
    _priceController.dispose();
    _cajasController.dispose();
    _unidadesController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) return;
      final data = await _client.from('categories').select().eq('empresa_id', empresaId).order('name');
      setState(() => _categories = List<Map<String, dynamic>>.from(data));
    } catch (_) {}
  }

  // ── Búsqueda por código de barras ──────────────────────────────────────
  Future<void> _searchByBarcode([String? code]) async {
    final value = (code ?? _barcodeController.text).trim();
    if (value.isEmpty) return;
    if (code != null) _barcodeController.text = value;

    setState(() { _isSearching = true; _foundProduct = null; _isNewProduct = false; _suggestions = []; });

    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) return;

      final data = await _client
          .from('products')
          .select('*, categories(id, name, description)')
          .eq('barcode', value)
          .eq('empresa_id', empresaId)
          .limit(1);

      if (data.isNotEmpty) {
        _fillFoundProduct(Product.fromJson(data.first));
      } else {
        // No existe → modo crear con el código ya ingresado
        setState(() {
          _isNewProduct = true;
          _barcodeNewCtrl.text = value;
        });
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() => _isSearching = false);
    }
  }

  // ── Búsqueda por nombre (con sugerencias) ─────────────────────────────
  Future<void> _searchByNameQuery(String query) async {
    if (query.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) return;
      final data = await _client
          .from('products')
          .select('*, categories(id, name, description)')
          .eq('empresa_id', empresaId)
          .ilike('name', '%${query.trim()}%')
          .limit(8);
      setState(() => _suggestions = (data as List).map((e) => Product.fromJson(e)).toList());
    } catch (_) {}
  }

  Future<void> _confirmNameSearch() async {
    final query = _nameSearchController.text.trim();
    if (query.isEmpty) return;
    setState(() { _isSearching = true; _foundProduct = null; _isNewProduct = false; _suggestions = []; });
    try {
      final empresaId = AuthService().currentEmpresaId;
      if (empresaId == null) return;
      final data = await _client
          .from('products')
          .select('*, categories(id, name, description)')
          .eq('empresa_id', empresaId)
          .ilike('name', '%$query%')
          .limit(1);
      if (data.isNotEmpty) {
        _fillFoundProduct(Product.fromJson(data.first));
      } else {
        setState(() {
          _isNewProduct = true;
          _nameController.text = query; // pre-llenar con lo que escribió
        });
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() => _isSearching = false);
    }
  }

  void _fillFoundProduct(Product p) {
    setState(() {
      _foundProduct    = p;
      _nameController.text  = p.name;
      _priceController.text = p.price.toStringAsFixed(2);
      _selectedCategoryId   = p.categoryId;
      _isNewProduct    = false;
      _suggestions     = [];
    });
  }

  Future<void> _scanBarcodeCamera() async {
    final code = await BarcodeScannerDialog.show(context);
    if (code != null && code.isNotEmpty) {
      setState(() => _searchByName = false);
      await _searchByBarcode(code);
    }
  }

  // ── Calcular cantidad total ────────────────────────────────────────────
  int get _totalUnidades {
    if (_isByBox) {
      final cajas    = int.tryParse(_cajasController.text) ?? 0;
      final unidades = int.tryParse(_unidadesController.text) ?? 0;
      return cajas * unidades;
    }
    return int.tryParse(_qtyController.text) ?? 0;
  }

  // ── Guardar ───────────────────────────────────────────────────────────
  Future<void> _save() async {
    final name  = _nameController.text.trim();
    final price = double.tryParse(_priceController.text) ?? 0;
    final qty   = _totalUnidades;
    final barcode = _foundProduct?.barcode ?? (_barcodeNewCtrl.text.trim().isEmpty ? null : _barcodeNewCtrl.text.trim());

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
      if (empresaId == null) return;

      if (_foundProduct != null) {
        // Producto existe → actualizar stock
        final nuevoStock = _foundProduct!.stockQuantity + qty;
        await _client.from('products').update({
          'stock_quantity': nuevoStock,
          'price': price,
          'category_id': _selectedCategoryId,
        }).eq('id', _foundProduct!.id).eq('empresa_id', empresaId);

        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ "${_foundProduct!.name}" actualizado → $nuevoStock unidades en stock'),
            backgroundColor: AppTheme.accentGreen,
          ),
        );
      } else {
        // Producto nuevo → crear
        await _client.from('products').insert({
          'name': name,
          'barcode': barcode,
          'price': price,
          'stock_quantity': qty,
          'category_id': _selectedCategoryId,
          'empresa_id': empresaId,
        });

        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Producto "$name" creado con $qty unidades'),
            backgroundColor: AppTheme.accentGreen,
          ),
        );
      }

      _resetForm();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  void _resetForm() {
    setState(() {
      _foundProduct = null;
      _isNewProduct = false;
      _suggestions  = [];
      _barcodeController.clear();
      _nameSearchController.clear();
      _nameController.clear();
      _barcodeNewCtrl.clear();
      _priceController.clear();
      _qtyController.text      = '1';
      _cajasController.text    = '1';
      _unidadesController.text = '1';
      _selectedCategoryId      = null;
      _isByBox                 = false;
    });
  }

  // ──────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final showForm = _foundProduct != null || _isNewProduct;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // ── PASO 1: Buscar producto ─────────────────────────────────
          _stepHeader('1', 'Buscar producto'),
          const SizedBox(height: 12),

          // Toggle: Código de barras / Nombre
          Container(
            decoration: BoxDecoration(
              color: AppTheme.bgCardHover,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Row(
              children: [
                _searchToggleBtn('Código de barras', Icons.qr_code_rounded, !_searchByName, () => setState(() { _searchByName = false; _suggestions = []; })),
                _searchToggleBtn('Por nombre',        Icons.search_rounded,  _searchByName,  () => setState(() { _searchByName = true;  _suggestions = []; })),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Campo de búsqueda
          if (!_searchByName) ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _barcodeController,
                    decoration: const InputDecoration(
                      hintText: 'Ingresa o escanea el código...',
                      prefixIcon: Icon(Icons.qr_code_rounded, size: 20),
                    ),
                    onSubmitted: (_) => _searchByBarcode(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _scanBarcodeCamera,
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                  style: IconButton.styleFrom(backgroundColor: AppTheme.accentGreen, foregroundColor: Colors.black),
                  tooltip: 'Escanear cámara',
                ),
                const SizedBox(width: 6),
                ElevatedButton(
                  onPressed: _isSearching ? null : _searchByBarcode,
                  child: _isSearching
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                      : const Text('Buscar'),
                ),
              ],
            ),
          ] else ...[
            // Búsqueda por nombre con sugerencias
            TextField(
              controller: _nameSearchController,
              decoration: InputDecoration(
                hintText: 'Ej: picaras, galleta, coca cola...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _isSearching
                    ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                    : IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: _confirmNameSearch),
              ),
              onChanged: _searchByNameQuery,
              onSubmitted: (_) => _confirmNameSearch(),
            ),
            // Sugerencias desplegables
            if (_suggestions.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  color: AppTheme.bgCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Column(
                  children: _suggestions.map((p) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.inventory_2_outlined, size: 18, color: AppTheme.accentGreen),
                    title: Text(p.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    subtitle: Text('Stock: ${p.stockQuantity} | S/ ${p.price.toStringAsFixed(2)}', style: const TextStyle(fontSize: 11)),
                    onTap: () {
                      _nameSearchController.text = p.name;
                      _fillFoundProduct(p);
                    },
                  )).toList(),
                ),
              ),
          ],

          // ── Banner resultado ───────────────────────────────────────
          if (_foundProduct != null) ...[
            const SizedBox(height: 14),
            _resultBanner(
              icon: Icons.check_circle_rounded,
              color: AppTheme.accentGreen,
              text: '${_foundProduct!.name}  •  Stock actual: ${_foundProduct!.stockQuantity} uds',
              sub: _foundProduct!.barcode != null ? 'Código: ${_foundProduct!.barcode}' : null,
            ),
          ],
          if (_isNewProduct) ...[
            const SizedBox(height: 14),
            _resultBanner(
              icon: Icons.add_circle_rounded,
              color: AppTheme.accentOrange,
              text: 'Producto no encontrado — se creará uno nuevo',
              sub: 'Completa los datos a continuación',
            ),
          ],

          // ── PASO 2: Datos del producto ─────────────────────────────
          if (showForm) ...[
            const SizedBox(height: 20),
            _stepHeader('2', _isNewProduct ? 'Datos del nuevo producto' : 'Confirmar datos'),
            const SizedBox(height: 12),

            // Nombre
            TextField(
              controller: _nameController,
              readOnly: _foundProduct != null,
              decoration: InputDecoration(
                labelText: 'Nombre del producto *',
                prefixIcon: const Icon(Icons.label_outline_rounded, size: 20),
                filled: _foundProduct != null,
              ),
            ),
            const SizedBox(height: 12),

            // Código de barras (solo si es nuevo)
            if (_isNewProduct) ...[
              TextField(
                controller: _barcodeNewCtrl,
                decoration: const InputDecoration(
                  labelText: 'Código de barras (opcional)',
                  hintText: 'Déjalo vacío si no tiene',
                  prefixIcon: Icon(Icons.qr_code_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Precio + Categoría
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Precio (S/)',
                      prefixIcon: Icon(Icons.attach_money_rounded, size: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedCategoryId,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    dropdownColor: AppTheme.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Sin categoría')),
                      ..._categories.map((c) => DropdownMenuItem(value: c['id'].toString(), child: Text(c['name'] ?? ''))),
                    ],
                    onChanged: (val) => setState(() => _selectedCategoryId = val),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // ── PASO 3: Cantidad ────────────────────────────────────
            _stepHeader('3', 'Cantidad a ingresar'),
            const SizedBox(height: 12),

            // Switch: unidades individuales vs cajas
            Container(
              decoration: BoxDecoration(
                color: AppTheme.bgCardHover,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _isByBox ? AppTheme.accentGreen.withValues(alpha: 0.5) : AppTheme.borderColor),
              ),
              child: SwitchListTile(
                value: _isByBox,
                activeColor: AppTheme.accentGreen,
                onChanged: (val) => setState(() => _isByBox = val),
                secondary: Icon(
                  _isByBox ? Icons.inventory_2_rounded : Icons.numbers_rounded,
                  color: _isByBox ? AppTheme.accentGreen : AppTheme.textSecondary,
                ),
                title: Text(
                  _isByBox ? 'Ingreso por Cajas' : 'Ingreso por Unidades',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: _isByBox ? AppTheme.accentGreen : AppTheme.textPrimary),
                ),
                subtitle: Text(
                  _isByBox ? 'Nº cajas × unidades por caja = total' : 'Ingresa directamente la cantidad',
                  style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                ),
              ),
            ),
            const SizedBox(height: 14),

            if (!_isByBox)
              TextField(
                controller: _qtyController,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Unidades a agregar *',
                  prefixIcon: Icon(Icons.add_rounded, size: 20),
                ),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cajasController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Nº de cajas',
                        prefixIcon: Icon(Icons.inventory_2_rounded, size: 20),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text('×', style: TextStyle(fontSize: 22, color: AppTheme.textSecondary, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _unidadesController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Uds por caja',
                        prefixIcon: Icon(Icons.grid_view_rounded, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
            ],

            // Preview total
            if (_totalUnidades > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppTheme.accentGreen.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppTheme.accentGreen, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(color: AppTheme.accentGreen, fontSize: 13),
                          children: [
                            if (_isByBox) ...[
                              TextSpan(text: '${_cajasController.text} cajas × ${_unidadesController.text} uds = '),
                            ],
                            TextSpan(text: '$_totalUnidades unidades', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            if (_foundProduct != null)
                              TextSpan(text: '  →  stock final: ${_foundProduct!.stockQuantity + _totalUnidades} uds'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),

            // ── Botones ────────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _resetForm,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Limpiar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _save,
                    icon: Icon(_foundProduct != null ? Icons.update_rounded : Icons.save_rounded, size: 18),
                    label: Text(
                      _foundProduct != null ? 'Actualizar stock' : 'Crear producto',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }

  // ── Widgets auxiliares ─────────────────────────────────────────────────

  Widget _stepHeader(String num, String label) {
    return Row(
      children: [
        Container(
          width: 26, height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppTheme.accentGreen, shape: BoxShape.circle),
          child: Text(num, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13)),
        ),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      ],
    );
  }

  Widget _searchToggleBtn(String label, IconData icon, bool active, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppTheme.accentGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: active ? Colors.black : AppTheme.textSecondary),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? Colors.black : AppTheme.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qtyToggleChip(String label, IconData icon, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppTheme.accentGreen.withValues(alpha: 0.15) : AppTheme.bgCardHover,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? AppTheme.accentGreen : AppTheme.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? AppTheme.accentGreen : AppTheme.textSecondary),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: active ? AppTheme.accentGreen : AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _resultBanner({required IconData icon, required Color color, required String text, String? sub}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
                if (sub != null) Text(sub, style: TextStyle(color: color.withValues(alpha: 0.7), fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

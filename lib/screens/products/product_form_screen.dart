import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dropdown_search/dropdown_search.dart';
import '../../models/product.dart';
import '../../models/category.dart';
import '../../repositories/product_repository.dart';
import '../../repositories/category_repository.dart';
import '../../core/theme.dart';

class ProductFormScreen extends StatefulWidget {
  final String? productId; // Si es null, es modo Crear. Si tiene valor, es modo Editar.

  const ProductFormScreen({super.key, this.productId});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _productRepo = ProductRepository();
  final _categoryRepo = CategoryRepository();
  
  bool _isLoading = false;
  
  // Controladores
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _barcodeController = TextEditingController();
  final _priceController = TextEditingController();
  final _stockController = TextEditingController();
  
  Category? _selectedCategory;
  List<Category> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      _categories = await _categoryRepo.getAll();
      
      if (widget.productId != null) {
        final products = await _productRepo.getAll();
        final current = products.firstWhere((p) => p.id == widget.productId);
        
        _nameController.text = current.name;
        _descriptionController.text = current.description ?? '';
        _barcodeController.text = current.barcode ?? '';
        _priceController.text = current.price.toString();
        _stockController.text = current.stockQuantity.toString();
        
        if (current.categoryId != null) {
          _selectedCategory = _categories.firstWhere(
            (c) => c.id == current.categoryId,
            orElse: () => _categories.first,
          );
        }
      } else {
        _stockController.text = '0'; // Default stock for new product
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar datos: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isLoading = true);
    try {
      final product = Product(
        id: widget.productId ?? '', // Se ignora en Supabase al insertar
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
        barcode: _barcodeController.text.trim().isEmpty ? null : _barcodeController.text.trim(),
        price: double.parse(_priceController.text),
        stockQuantity: int.parse(_stockController.text),
        categoryId: _selectedCategory?.id,
      );

      if (widget.productId == null) {
        await _productRepo.create(product);
      } else {
        await _productRepo.update(product);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Producto guardado exitosamente')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _barcodeController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.productId == null ? 'Nuevo Producto' : 'Editar Producto'),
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
                        constraints: const BoxConstraints(maxWidth: 800),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Información Principal', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18)),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _nameController,
                                      decoration: const InputDecoration(
                                        labelText: 'Nombre *',
                                        prefixIcon: Icon(Icons.label_rounded, size: 20, color: AppTheme.textSecondary),
                                      ),
                                      validator: (val) => val == null || val.isEmpty ? 'Requerido' : null,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _barcodeController,
                                      decoration: const InputDecoration(
                                        labelText: 'Código / SKU',
                                        prefixIcon: Icon(Icons.qr_code_rounded, size: 20, color: AppTheme.textSecondary),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _descriptionController,
                                decoration: const InputDecoration(labelText: 'Descripción (opcional)'),
                                maxLines: 3,
                              ),
                              const SizedBox(height: 32),
                              Text('Precios e Inventario', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18)),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _priceController,
                                      decoration: const InputDecoration(
                                        labelText: 'Precio *', 
                                        prefixIcon: Icon(Icons.attach_money_rounded, size: 20, color: AppTheme.textSecondary),
                                      ),
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      validator: (val) {
                                        if (val == null || val.isEmpty) return 'Requerido';
                                        if (double.tryParse(val) == null) return 'Número inválido';
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _stockController,
                                      decoration: const InputDecoration(labelText: 'Stock Inicial *'),
                                      keyboardType: TextInputType.number,
                                      enabled: widget.productId == null, // Solo editable al crear
                                      validator: (val) {
                                        if (val == null || val.isEmpty) return 'Requerido';
                                        if (int.tryParse(val) == null) return 'Debe ser entero';
                                        return null;
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              DropdownButtonFormField<Category>(
                                decoration: const InputDecoration(
                                  labelText: "Categoría",
                                  hintText: "Seleccione una categoría",
                                  prefixIcon: Icon(Icons.category_rounded, size: 20, color: AppTheme.textSecondary),
                                ),
                                dropdownColor: AppTheme.bgCardHover,
                                items: _categories.map((Category c) {
                                  return DropdownMenuItem<Category>(
                                    value: c,
                                    child: Text(c.name, style: const TextStyle(color: AppTheme.textPrimary)),
                                  );
                                }).toList(),
                                value: _selectedCategory,
                                onChanged: (Category? data) => setState(() => _selectedCategory = data),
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
                      constraints: const BoxConstraints(maxWidth: 800),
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
                              onPressed: _saveProduct,
                              icon: const Icon(Icons.save_rounded, size: 18),
                              label: const Text('Guardar Producto'),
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

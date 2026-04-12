import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/product.dart';
import '../models/category.dart';
import '../models/inventory_transaction.dart';
import '../services/auth_service.dart';

class InventoryRepository {
  final SupabaseClient _client = Supabase.instance.client;

  // --- Categories ---

  Future<List<Category>> getCategories() async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return [];
    
    final response = await _client
        .from('categories')
        .select()
        .eq('empresa_id', empresaId)
        .order('name');
    return (response as List).map((json) => Category.fromJson(json)).toList();
  }

  Future<Category> createCategory(Category category) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) throw Exception('No hay sesión de empresa activa.');
    
    final json = category.toJson();
    json['empresa_id'] = empresaId;
    final response = await _client
        .from('categories')
        .insert(json)
        .select()
        .single();
    return Category.fromJson(response);
  }

  // --- Products ---

  Future<List<Product>> getProducts({String? categoryId}) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return [];
    
    var query = _client.from('products').select().eq('empresa_id', empresaId);
    if (categoryId != null) {
      query = query.eq('category_id', categoryId);
    }
    final response = await query.order('name');
    return (response as List).map((json) => Product.fromJson(json)).toList();
  }

  Future<Product?> getProductByBarcode(String barcode) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return null;
    
    final response = await _client
        .from('products')
        .select()
        .eq('barcode', barcode)
        .eq('empresa_id', empresaId)
        .maybeSingle();
    if (response == null) return null;
    return Product.fromJson(response);
  }

  Future<Product> createProduct(Product product) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) throw Exception('No hay sesión de empresa activa.');
    
    final json = product.toJson();
    json['empresa_id'] = empresaId;
    final response = await _client
        .from('products')
        .insert(json)
        .select()
        .single();
    return Product.fromJson(response);
  }

  Future<Product> updateProduct(Product product) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) throw Exception('No hay sesión de empresa activa.');
    
    final response = await _client
        .from('products')
        .update(product.toJson())
        .eq('id', product.id)
        .eq('empresa_id', empresaId)
        .select()
        .single();
    return Product.fromJson(response);
  }

  Future<void> deleteProduct(String id) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return;
    await _client.from('products').delete().eq('id', id).eq('empresa_id', empresaId);
  }

  // --- Inventory Transactions ---

  Future<List<InventoryTransaction>> getTransactions(String productId) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return [];
    
    final response = await _client
        .from('inventory_transactions')
        .select()
        .eq('product_id', productId)
        .eq('empresa_id', empresaId)
        .order('transaction_date', ascending: false);
    return (response as List)
        .map((json) => InventoryTransaction.fromJson(json))
        .toList();
  }

  Future<void> recordTransaction({
    required String productId,
    required String transactionType,
    required int quantity,
    String? notes,
  }) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) throw Exception('No hay sesión de empresa activa.');

    final productData =
        await _client.from('products').select().eq('id', productId).eq('empresa_id', empresaId).single();
    
    int currentStock = productData['stock_quantity'] as int? ?? 0;
    int newStock = transactionType == 'IN'
        ? currentStock + quantity
        : currentStock - quantity;

    if (newStock < 0) {
      throw Exception('Inventario insuficiente');
    }

    // Update product stock
    await _client
        .from('products')
        .update({'stock_quantity': newStock})
        .eq('id', productId)
        .eq('empresa_id', empresaId);
    
    // Insert transaction record
    final transaction = InventoryTransaction(
      id: '',
      productId: productId,
      transactionType: transactionType,
      quantity: quantity,
      transactionDate: DateTime.now(),
      notes: notes,
      empresaId: empresaId,
    );

    await _client
        .from('inventory_transactions')
        .insert(transaction.toJson());
  }
}

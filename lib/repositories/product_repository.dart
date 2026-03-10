import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/product.dart';

class ProductRepository {
  final _client = Supabase.instance.client;

  Future<List<Product>> getAll() async {
    final data = await _client
        .from('products')
        .select('*, categories(id, name, description)')
        .order('name');
    return data.map((e) => Product.fromJson(e)).toList();
  }

  Future<void> create(Product product) async {
    await _client.from('products').insert(product.toJson());
  }

  Future<void> update(Product product) async {
    await _client
        .from('products')
        .update(product.toJson())
        .eq('id', product.id);
  }

  Future<void> delete(String id) async {
    await _client.from('products').delete().eq('id', id);
  }

  // Buscar por nombre o código de barras
  Future<List<Product>> search(String query) async {
    final data = await _client
        .from('products')
        .select('*, categories(id, name, description)')
        .or('name.ilike.%$query%,barcode.ilike.%$query%')
        .order('name');
    return data.map((e) => Product.fromJson(e)).toList();
  }
}

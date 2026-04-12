import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/product.dart';
import '../services/auth_service.dart';

class ProductRepository {
  final _client = Supabase.instance.client;

  Future<List<Product>> getAll() async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return [];
    
    final data = await _client
        .from('products')
        .select('*, categories(id, name, description)')
        .eq('empresa_id', empresaId)
        .order('name');
    return data.map((e) => Product.fromJson(e)).toList();
  }

  Future<void> create(Product product) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) throw Exception('No hay sesión de empresa activa.');
    
    final json = product.toJson();
    json['empresa_id'] = empresaId;
    await _client.from('products').insert(json);
  }

  Future<void> update(Product product) async {
    await _client
        .from('products')
        .update(product.toJson())
        .eq('id', product.id);
  }

  Future<void> delete(String id) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return;
    
    await _client.from('products').delete()
        .eq('id', id)
        .eq('empresa_id', empresaId);
  }

  // Buscar por nombre o código de barras
  Future<List<Product>> search(String query) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return [];

    final data = await _client
        .from('products')
        .select('*, categories(id, name, description)')
        .eq('empresa_id', empresaId)
        .or('name.ilike.%$query%,barcode.ilike.%$query%')
        .order('name');
    return data.map((e) => Product.fromJson(e)).toList();
  }
}

import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/category.dart';
import '../services/auth_service.dart';

class CategoryRepository {
  final _client = Supabase.instance.client;

  Future<List<Category>> getAll() async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return [];
    
    final data = await _client
        .from('categories')
        .select()
        .eq('empresa_id', empresaId)
        .order('name');
    return data.map((e) => Category.fromJson(e)).toList();
  }

  Future<void> create(Category category) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) throw Exception('No hay sesión de empresa activa.');
    
    final json = category.toJson();
    json['empresa_id'] = empresaId;
    await _client.from('categories').insert(json);
  }

  Future<void> update(Category category) async {
    await _client
        .from('categories')
        .update(category.toJson())
        .eq('id', category.id);
  }

  Future<void> delete(String id) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return;
    
    await _client.from('categories').delete()
        .eq('id', id)
        .eq('empresa_id', empresaId);
  }
}

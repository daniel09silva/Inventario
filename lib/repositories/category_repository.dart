import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/category.dart';

class CategoryRepository {
  final _client = Supabase.instance.client;

  Future<List<Category>> getAll() async {
    final data = await _client.from('categories').select().order('name');
    return data.map((e) => Category.fromJson(e)).toList();
  }

  Future<void> create(Category category) async {
    await _client.from('categories').insert(category.toJson());
  }

  Future<void> update(Category category) async {
    await _client
        .from('categories')
        .update(category.toJson())
        .eq('id', category.id);
  }

  Future<void> delete(String id) async {
    await _client.from('categories').delete().eq('id', id);
  }
}

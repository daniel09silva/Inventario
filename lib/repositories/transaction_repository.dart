import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/inventory_transaction.dart';
import '../services/auth_service.dart';

class TransactionRepository {
  final _client = Supabase.instance.client;

  Future<List<InventoryTransaction>> getAll() async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return [];
    final data = await _client
        .from('inventory_transactions')
        .select('*, products(*), profiles(email)')
        .eq('empresa_id', empresaId)
        .order('transaction_date', ascending: false);
    return data.map((e) => InventoryTransaction.fromJson(e)).toList();
  }

  Future<List<InventoryTransaction>> getSales(DateTime startDate, DateTime endDate) async {
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) return [];
    final data = await _client
        .from('inventory_transactions')
        .select('*, products(*), profiles(email)')
        .eq('transaction_type', 'OUT')
        .eq('empresa_id', empresaId)
        .gte('transaction_date', startDate.toIso8601String())
        .lte('transaction_date', endDate.toIso8601String())
        .order('transaction_date', ascending: false);
    return data.map((e) => InventoryTransaction.fromJson(e)).toList();
  }

  Future<void> registerTransaction(InventoryTransaction tx) async {
    // 1. Obtener stock actual
    final empresaId = AuthService().currentEmpresaId;
    if (empresaId == null) throw Exception('No se pudo obtener el ID de la empresa');
    final productData = await _client
        .from('products')
        .select('stock_quantity')
        .eq('id', tx.productId)
        .eq('empresa_id', empresaId)
        .single();
    
    final currentStock = productData['stock_quantity'] as int;

    // 2. Validar si es salida (doble check en backend)
    if (tx.transactionType == 'OUT' && currentStock < tx.quantity) {
      throw Exception('Stock insuficiente. Disponible: $currentStock');
    }

    // 3. Calcular nuevo stock
    final newStock = tx.transactionType == 'IN' 
        ? currentStock + tx.quantity 
        : currentStock - tx.quantity;

    // 4. Insertar transacción
    final json = tx.toJson();
    json['empresa_id'] = empresaId;
    await _client.from('inventory_transactions').insert(json);

    // 5. Actualizar stock directamente
    await _client
        .from('products')
        .update({'stock_quantity': newStock})
        .eq('id', tx.productId)
        .eq('empresa_id', empresaId);
  }
}

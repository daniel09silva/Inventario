import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/inventory_transaction.dart';

class TransactionRepository {
  final _client = Supabase.instance.client;

  Future<List<InventoryTransaction>> getAll() async {
    final data = await _client
        .from('inventory_transactions')
        .select('*, products(*), profiles(email)')
        .order('transaction_date', ascending: false);
    return data.map((e) => InventoryTransaction.fromJson(e)).toList();
  }

  Future<void> registerTransaction(InventoryTransaction tx) async {
    // 1. Obtener stock actual
    final productData = await _client
        .from('products')
        .select('stock_quantity')
        .eq('id', tx.productId)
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
    await _client.from('inventory_transactions').insert(tx.toJson());

    // 5. Actualizar stock directamente
    await _client
        .from('products')
        .update({'stock_quantity': newStock})
        .eq('id', tx.productId);
  }
}

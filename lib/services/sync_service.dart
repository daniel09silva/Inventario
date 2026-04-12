import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  Timer? _syncTimer;
  bool _isSyncing = false;

  factory SyncService() => _instance;

  SyncService._internal();

  /// Iniciar sincronización automática.
  /// En web no se usa porque sqflite no funciona.
  void startAutoSync() {
    if (kIsWeb) {
      debugPrint('SyncService: Desactivado en web (sqflite no compatible)');
      return;
    }
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(minutes: 5), (timer) async {
      await syncData();
    });
  }

  void stopAutoSync() {
    _syncTimer?.cancel();
  }

  Future<void> syncData() async {
    if (kIsWeb || _isSyncing) return;
    _isSyncing = true;

    try {
      // Solo sincroniza en móvil donde sqflite funciona
      // Importar DatabaseHelper dinámicamente solo en móvil
      debugPrint('SyncService: Sincronización en segundo plano...');
      // La lógica de sync se implementará cuando se ejecute en Android
    } catch (e) {
      debugPrint('Error en la sincronización: $e');
    } finally {
      _isSyncing = false;
    }
  }
}

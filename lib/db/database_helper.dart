import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'pos_system.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Tabla Productos
    await db.execute('''
      CREATE TABLE productos (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        codigo_barras TEXT UNIQUE,
        precio REAL NOT NULL,
        stock INTEGER NOT NULL,
        alerta_stock_bajo INTEGER DEFAULT 5
      )
    ''');

    // Tabla Ventas
    await db.execute('''
      CREATE TABLE ventas (
        id TEXT PRIMARY KEY,
        fecha TEXT NOT NULL,
        total REAL NOT NULL,
        metodo_pago TEXT NOT NULL,
        synced INTEGER DEFAULT 0
      )
    ''');

    // Tabla Detalle Ventas
    await db.execute('''
      CREATE TABLE detalle_ventas (
        id TEXT PRIMARY KEY,
        venta_id TEXT NOT NULL,
        producto_id TEXT NOT NULL,
        cantidad INTEGER NOT NULL,
        precio_unitario REAL NOT NULL,
        subtotal REAL NOT NULL,
        FOREIGN KEY (venta_id) REFERENCES ventas (id) ON DELETE CASCADE,
        FOREIGN KEY (producto_id) REFERENCES productos (id)
      )
    ''');

    // Tabla Caja
    await db.execute('''
      CREATE TABLE caja (
        id TEXT PRIMARY KEY,
        fecha_apertura TEXT NOT NULL,
        monto_apertura REAL NOT NULL,
        fecha_cierre TEXT,
        monto_cierre REAL,
        total_ingresos REAL DEFAULT 0,
        estado TEXT NOT NULL -- 'abierta', 'cerrada'
      )
    ''');
  }

  // --- MÉTODOS CRUD PRODUCTOS ---
  Future<int> insertProduct(Map<String, dynamic> row) async {
    Database db = await database;
    return await db.insert('productos', row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> queryAllProducts() async {
    Database db = await database;
    return await db.query('productos');
  }

  Future<int> updateProduct(Map<String, dynamic> row) async {
    Database db = await database;
    String id = row['id'];
    return await db.update('productos', row, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteProduct(String id) async {
    Database db = await database;
    return await db.delete('productos', where: 'id = ?', whereArgs: [id]);
  }

  // --- MÉTODOS VENTAS ---
  Future<void> registerSale(Map<String, dynamic> sale, List<Map<String, dynamic>> details) async {
    Database db = await database;
    await db.transaction((txn) async {
      await txn.insert('ventas', sale);
      for (var detail in details) {
        await txn.insert('detalle_ventas', detail);
        // Actualizar stock
        await txn.execute(
          'UPDATE productos SET stock = stock - ? WHERE id = ?',
          [detail['cantidad'], detail['producto_id']],
        );
      }
    });
  }

  Future<List<Map<String, dynamic>>> queryUnsyncedSales() async {
    Database db = await database;
    return await db.query('ventas', where: 'synced = ?', whereArgs: [0]);
  }

  Future<void> markSaleAsSynced(String saleId) async {
    Database db = await database;
    await db.update('ventas', {'synced': 1}, where: 'id = ?', whereArgs: [saleId]);
  }

  // --- MÉTODOS CAJA ---
  Future<int> openCaja(Map<String, dynamic> row) async {
    Database db = await database;
    return await db.insert('caja', row);
  }

  Future<int> closeCaja(String id, double montoCierre, double totalIngresos) async {
    Database db = await database;
    return await db.update(
      'caja',
      {
        'monto_cierre': montoCierre,
        'total_ingresos': totalIngresos,
        'fecha_cierre': DateTime.now().toIso8601String(),
        'estado': 'cerrada'
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

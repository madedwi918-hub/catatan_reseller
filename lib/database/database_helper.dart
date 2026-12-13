import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Singleton SQLite helper managing database initialization, schema, and lifecycle.
class DatabaseHelper {
  DatabaseHelper._internal();

  static final DatabaseHelper instance = DatabaseHelper._internal();

  static const String databaseName = 'catatan_reseller.db';
  static const int databaseVersion = 1;

  static const String tableProduk = 'produk';
  static const String tablePesanan = 'pesanan';

  Database? _database;
  Future<Database>? _initializingFuture;
  String? _customPath;

  /// Returns the open database instance, initializing it once on first access.
  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }

    _initializingFuture ??= _initDatabase().whenComplete(() {
      _initializingFuture = null;
    });
    _database = await _initializingFuture;
    return _database!;
  }

  /// Overrides the database path in tests and closes any active connection.
  @visibleForTesting
  Future<void> resetForTest({String? databasePath}) async {
    await close();
    _customPath = databasePath;
  }

  Future<Database> _initDatabase() async {
    final dbPath = _customPath ?? join(await getDatabasesPath(), databaseName);
    return openDatabase(
      dbPath,
      version: databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableProduk (
        id INTEGER PRIMARY KEY,
        nama TEXT NOT NULL,
        harga_modal INTEGER NOT NULL CHECK(harga_modal >= 0),
        harga_jual INTEGER NOT NULL CHECK(harga_jual > 0),
        stok INTEGER NOT NULL CHECK(stok >= 0)
      )
    ''');

    await db.execute('''
      CREATE TABLE $tablePesanan (
        id INTEGER PRIMARY KEY,
        produk_id INTEGER NOT NULL REFERENCES $tableProduk(id) ON DELETE RESTRICT,
        jumlah INTEGER NOT NULL CHECK(jumlah > 0),
        marketplace TEXT NOT NULL,
        harga_modal_snapshot INTEGER NOT NULL CHECK(harga_modal_snapshot >= 0),
        harga_jual_snapshot INTEGER NOT NULL CHECK(harga_jual_snapshot > 0),
        tanggal_pesan TEXT NOT NULL,
        tanggal_selesai TEXT NULL,
        status TEXT NOT NULL CHECK(status IN ('Dikemas','Dikirim','Selesai','Retur'))
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_pesanan_produk_id ON $tablePesanan(produk_id)',
    );
    await db.execute(
      'CREATE INDEX idx_pesanan_status ON $tablePesanan(status)',
    );
    await db.execute(
      'CREATE INDEX idx_pesanan_tanggal_selesai ON $tablePesanan(tanggal_selesai)',
    );
  }

  /// Closes the active database connection if open.
  Future<void> close() async {
    final db = _database;
    _database = null;
    _initializingFuture = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}

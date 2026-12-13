import 'package:sqflite/sqflite.dart';

import '../models/produk.dart';
import 'database_helper.dart';

/// Exception thrown when a product cannot be deleted because it has order history.
class ProdukHasHistoryException implements Exception {
  const ProdukHasHistoryException([
    this.message =
        'Produk tidak dapat dihapus karena sudah memiliki riwayat pesanan.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// Data Access Object for managing `produk` records in SQLite.
class ProdukDao {
  ProdukDao({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<Database> get _db => _databaseHelper.database;

  Produk _validateAndNormalize(Produk produk) {
    final trimmedNama = produk.nama.trim();
    if (trimmedNama.isEmpty) {
      throw ArgumentError.value(produk.nama, 'nama', 'Nama produk wajib diisi');
    }
    if (produk.hargaModal < 0) {
      throw ArgumentError.value(
        produk.hargaModal,
        'hargaModal',
        'Harga modal tidak boleh negatif',
      );
    }
    if (produk.hargaJual <= 0) {
      throw ArgumentError.value(
        produk.hargaJual,
        'hargaJual',
        'Harga jual harus lebih dari 0',
      );
    }
    if (produk.stok < 0) {
      throw ArgumentError.value(
        produk.stok,
        'stok',
        'Stok tidak boleh negatif',
      );
    }

    return produk.copyWith(nama: trimmedNama);
  }

  /// Inserts a new [Produk] and returns its generated row ID.
  Future<int> insert(Produk produk) async {
    final normalized = _validateAndNormalize(produk);
    final db = await _db;
    final map = normalized.toMap()..remove('id');
    return db.insert(DatabaseHelper.tableProduk, map);
  }

  /// Fetches all products ordered by name, optionally filtered by [query].
  Future<List<Produk>> getAll({String? query}) async {
    final db = await _db;
    final trimmed = query?.trim() ?? '';

    final List<Map<String, Object?>> rows;
    if (trimmed.isEmpty) {
      rows = await db.query(
        DatabaseHelper.tableProduk,
        orderBy: 'LOWER(nama) ASC, id ASC',
      );
    } else {
      rows = await db.query(
        DatabaseHelper.tableProduk,
        where: 'LOWER(nama) LIKE ?',
        whereArgs: ['%${trimmed.toLowerCase()}%'],
        orderBy: 'LOWER(nama) ASC, id ASC',
      );
    }

    return rows.map(Produk.fromMap).toList(growable: false);
  }

  /// Searches products whose name contains [keyword] (case-insensitive).
  Future<List<Produk>> searchByName(String keyword) {
    return getAll(query: keyword);
  }

  /// Fetches a single [Produk] by its [id], or `null` if not found.
  Future<Produk?> getById(int id) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseHelper.tableProduk,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Produk.fromMap(rows.first);
  }

  /// Updates an existing [Produk] and returns the number of affected rows.
  Future<int> update(Produk produk) async {
    final id = produk.id;
    if (id == null) {
      throw ArgumentError.value(
        produk.id,
        'id',
        'ID produk wajib ada saat memperbarui data',
      );
    }

    final normalized = _validateAndNormalize(produk);
    final db = await _db;
    final map = normalized.toMap()..remove('id');
    return db.update(
      DatabaseHelper.tableProduk,
      map,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Returns `true` if the product with [produkId] is referenced by any order.
  Future<bool> hasRiwayatPesanan(int produkId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT 1 FROM ${DatabaseHelper.tablePesanan} WHERE produk_id = ? LIMIT 1',
      [produkId],
    );
    return rows.isNotEmpty;
  }

  /// Deletes a product by [id]. Throws [ProdukHasHistoryException] if it has order history.
  Future<int> delete(int id) async {
    final hasHistory = await hasRiwayatPesanan(id);
    if (hasHistory) {
      throw const ProdukHasHistoryException();
    }

    final db = await _db;
    return db.delete(
      DatabaseHelper.tableProduk,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/pesanan.dart';
import '../utils/date_formatter.dart';
import '../utils/profit_calculator.dart';
import 'database_helper.dart';

/// Base exception for order domain errors.
class PesananException implements Exception {
  const PesananException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thrown when requested order quantity exceeds available product stock.
class StokTidakCukupException extends PesananException {
  const StokTidakCukupException({required this.tersedia, required this.diminta})
    : super('Stok tidak mencukupi. Tersedia: $tersedia, diminta: $diminta.');

  final int tersedia;
  final int diminta;
}

/// Thrown when a product referenced by an order cannot be found.
class ProdukTidakDitemukanException extends PesananException {
  const ProdukTidakDitemukanException()
    : super('Produk tidak ditemukan di database.');
}

/// Thrown when an order cannot be found.
class PesananTidakDitemukanException extends PesananException {
  const PesananTidakDitemukanException()
    : super('Pesanan tidak ditemukan di database.');
}

/// Thrown when an order status transition is not allowed.
class TransisiStatusTidakValidException extends PesananException {
  const TransisiStatusTidakValidException(super.message);
}

/// Order record joined with its product name and calculated fee/profit summary.
class PesananDetail {
  const PesananDetail({
    required this.pesanan,
    required this.namaProduk,
    required this.ringkasan,
  });

  final Pesanan pesanan;
  final String namaProduk;
  final RingkasanLabaPesanan ringkasan;
}

/// Data Access Object for managing `pesanan` records with atomic stock updates.
class PesananDao {
  PesananDao({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<Database> get _db => _databaseHelper.database;

  /// Validates whether transitioning from [dari] to [ke] is allowed.
  static bool isValidTransition(StatusPesanan dari, StatusPesanan ke) {
    return switch (dari) {
      StatusPesanan.dikemas =>
        ke == StatusPesanan.dikirim || ke == StatusPesanan.retur,
      StatusPesanan.dikirim =>
        ke == StatusPesanan.selesai || ke == StatusPesanan.retur,
      StatusPesanan.selesai => ke == StatusPesanan.retur,
      StatusPesanan.retur => false,
    };
  }

  /// Returns allowed next statuses for [current].
  static List<StatusPesanan> allowedNextStatuses(StatusPesanan current) {
    return switch (current) {
      StatusPesanan.dikemas => const [
        StatusPesanan.dikirim,
        StatusPesanan.retur,
      ],
      StatusPesanan.dikirim => const [
        StatusPesanan.selesai,
        StatusPesanan.retur,
      ],
      StatusPesanan.selesai => const [StatusPesanan.retur],
      StatusPesanan.retur => const [],
    };
  }

  /// Creates a new order with status `Dikemas`, price snapshots, and atomic stock deduction.
  Future<int> createPesanan({
    required int produkId,
    required int jumlah,
    required String marketplace,
    String? tanggalPesan,
    @visibleForTesting Future<void> Function(Transaction txn)? beforeInsertHook,
  }) async {
    if (jumlah <= 0) {
      throw ArgumentError.value(
        jumlah,
        'jumlah',
        'Jumlah pesanan harus lebih dari 0',
      );
    }

    final trimmedMarketplace = marketplace.trim();
    if (trimmedMarketplace.isEmpty) {
      throw ArgumentError.value(
        marketplace,
        'marketplace',
        'Nama marketplace wajib diisi',
      );
    }

    final effectiveTanggalPesan =
        (tanggalPesan != null && tanggalPesan.trim().isNotEmpty)
        ? tanggalPesan.trim()
        : DateFormatter.todayIsoDate();

    final db = await _db;
    return db.transaction<int>((txn) async {
      final produkRows = await txn.query(
        DatabaseHelper.tableProduk,
        where: 'id = ?',
        whereArgs: [produkId],
        limit: 1,
      );
      if (produkRows.isEmpty) {
        throw const ProdukTidakDitemukanException();
      }

      final produkRow = produkRows.first;
      final hargaModal = (produkRow['harga_modal'] as num).toInt();
      final hargaJual = (produkRow['harga_jual'] as num).toInt();
      final stokTersedia = (produkRow['stok'] as num).toInt();

      if (hargaModal < 0 || hargaJual <= 0) {
        throw const PesananException(
          'Harga produk tidak valid untuk membuat pesanan.',
        );
      }

      if (stokTersedia < jumlah) {
        throw StokTidakCukupException(tersedia: stokTersedia, diminta: jumlah);
      }

      final updatedRows = await txn.rawUpdate(
        'UPDATE ${DatabaseHelper.tableProduk} '
        'SET stok = stok - ? '
        'WHERE id = ? AND stok >= ?',
        [jumlah, produkId, jumlah],
      );
      if (updatedRows != 1) {
        throw StokTidakCukupException(tersedia: stokTersedia, diminta: jumlah);
      }

      if (beforeInsertHook != null) {
        await beforeInsertHook(txn);
      }

      final pesanan = Pesanan(
        produkId: produkId,
        jumlah: jumlah,
        marketplace: trimmedMarketplace,
        hargaModalSnapshot: hargaModal,
        hargaJualSnapshot: hargaJual,
        tanggalPesan: effectiveTanggalPesan,
        tanggalSelesai: null,
        status: StatusPesanan.dikemas,
      );

      return txn.insert(DatabaseHelper.tablePesanan, pesanan.toMap());
    });
  }

  /// Atomically transitions order status and restores stock once when returning.
  Future<void> updateStatus({
    required int pesananId,
    required StatusPesanan statusBaru,
    String? tanggalSelesai,
    @visibleForTesting
    Future<void> Function(Transaction txn)? afterStatusUpdateHook,
  }) async {
    final db = await _db;
    await db.transaction<void>((txn) async {
      final rows = await txn.query(
        DatabaseHelper.tablePesanan,
        where: 'id = ?',
        whereArgs: [pesananId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const PesananTidakDitemukanException();
      }

      final existing = Pesanan.fromMap(rows.first);
      if (!isValidTransition(existing.status, statusBaru)) {
        throw TransisiStatusTidakValidException(
          'Transisi status dari ${existing.status.label} ke ${statusBaru.label} tidak diizinkan.',
        );
      }

      final String? nextTanggalSelesai = switch (statusBaru) {
        StatusPesanan.selesai =>
          (tanggalSelesai != null && tanggalSelesai.trim().isNotEmpty)
              ? tanggalSelesai.trim()
              : DateFormatter.todayIsoDate(),
        StatusPesanan.retur => existing.tanggalSelesai,
        StatusPesanan.dikirim => null,
        StatusPesanan.dikemas => null,
      };

      final updatedRows = await txn.update(
        DatabaseHelper.tablePesanan,
        {'status': statusBaru.label, 'tanggal_selesai': nextTanggalSelesai},
        where: 'id = ? AND status = ?',
        whereArgs: [pesananId, existing.status.label],
      );
      if (updatedRows != 1) {
        throw const TransisiStatusTidakValidException(
          'Status pesanan telah berubah. Silakan muat ulang data.',
        );
      }

      if (afterStatusUpdateHook != null) {
        await afterStatusUpdateHook(txn);
      }

      if (statusBaru == StatusPesanan.retur) {
        await txn.rawUpdate(
          'UPDATE ${DatabaseHelper.tableProduk} SET stok = stok + ? WHERE id = ?',
          [existing.jumlah, existing.produkId],
        );
      }
    });
  }

  /// Fetches a single [Pesanan] by [id], or `null` if not found.
  Future<Pesanan?> getById(int id) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseHelper.tablePesanan,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Pesanan.fromMap(rows.first);
  }

  /// Fetches a single [PesananDetail] joined with product name and profit summary.
  Future<PesananDetail?> getDetailById(int id) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT p.*, pr.nama AS nama_produk
      FROM ${DatabaseHelper.tablePesanan} p
      INNER JOIN ${DatabaseHelper.tableProduk} pr ON pr.id = p.produk_id
      WHERE p.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return _mapDetail(rows.first);
  }

  /// Fetches all orders joined with product name and calculated fee/profit, optionally filtered by [status].
  Future<List<PesananDetail>> getAllWithProduk({StatusPesanan? status}) async {
    final db = await _db;
    final List<Map<String, Object?>> rows;

    if (status == null) {
      rows = await db.rawQuery('''
        SELECT p.*, pr.nama AS nama_produk
        FROM ${DatabaseHelper.tablePesanan} p
        INNER JOIN ${DatabaseHelper.tableProduk} pr ON pr.id = p.produk_id
        ORDER BY p.tanggal_pesan DESC, p.id DESC
      ''');
    } else {
      rows = await db.rawQuery(
        '''
        SELECT p.*, pr.nama AS nama_produk
        FROM ${DatabaseHelper.tablePesanan} p
        INNER JOIN ${DatabaseHelper.tableProduk} pr ON pr.id = p.produk_id
        WHERE p.status = ?
        ORDER BY p.tanggal_pesan DESC, p.id DESC
        ''',
        [status.label],
      );
    }

    return rows.map(_mapDetail).toList(growable: false);
  }

  /// Computes fee and profit breakdown for [pesanan].
  RingkasanLabaPesanan hitungRingkasan(Pesanan pesanan) {
    return ProfitCalculator.hitungUntukPesanan(pesanan);
  }

  PesananDetail _mapDetail(Map<String, Object?> row) {
    final pesanan = Pesanan.fromMap(row);
    final namaProduk = row['nama_produk'] as String;
    return PesananDetail(
      pesanan: pesanan,
      namaProduk: namaProduk,
      ringkasan: ProfitCalculator.hitungUntukPesanan(pesanan),
    );
  }
}

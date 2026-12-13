import 'package:sqflite/sqflite.dart';

import '../models/pesanan.dart';
import '../utils/date_formatter.dart';
import '../utils/profit_calculator.dart';
import 'database_helper.dart';

/// Top-selling product aggregate for a selected month based on completed units sold.
class ProdukTerlaris {
  const ProdukTerlaris({
    required this.produkId,
    required this.namaProduk,
    required this.totalUnitTerjual,
    required this.jumlahPesanan,
  });

  final int produkId;
  final String namaProduk;
  final int totalUnitTerjual;
  final int jumlahPesanan;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProdukTerlaris &&
        other.produkId == produkId &&
        other.namaProduk == namaProduk &&
        other.totalUnitTerjual == totalUnitTerjual &&
        other.jumlahPesanan == jumlahPesanan;
  }

  @override
  int get hashCode =>
      Object.hash(produkId, namaProduk, totalUnitTerjual, jumlahPesanan);
}

/// Monthly profit and best-selling product summary based on `Selesai` orders.
class LaporanBulanan {
  const LaporanBulanan({
    required this.bulan,
    required this.jumlahPesananSelesai,
    required this.totalUnitTerjual,
    required this.totalJual,
    required this.totalModal,
    required this.totalBiayaPlatform,
    required this.labaBersih,
    required this.produkTerlaris,
  });

  final String bulan;
  final int jumlahPesananSelesai;
  final int totalUnitTerjual;
  final int totalJual;
  final int totalModal;
  final int totalBiayaPlatform;
  final int labaBersih;
  final List<ProdukTerlaris> produkTerlaris;
}

/// Real-time dashboard summary aggregated from `produk` and `pesanan` tables.
class RingkasanDashboard {
  const RingkasanDashboard({
    required this.bulan,
    required this.totalStokTersedia,
    required this.jumlahProduk,
    required this.pesananAktif,
    required this.pesananDikemas,
    required this.pesananDikirim,
    required this.labaBulanIni,
    required this.jumlahPesananSelesaiBulanIni,
  });

  final String bulan;
  final int totalStokTersedia;
  final int jumlahProduk;
  final int pesananAktif;
  final int pesananDikemas;
  final int pesananDikirim;
  final int labaBulanIni;
  final int jumlahPesananSelesaiBulanIni;
}

/// Single monthly profit data point derived from [ReportDao.getLaporanBulanan].
class LabaBulananPoint {
  const LabaBulananPoint({required this.bulan, required this.labaBersih});

  final String bulan;
  final int labaBersih;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LabaBulananPoint &&
        other.bulan == bulan &&
        other.labaBersih == labaBersih;
  }

  @override
  int get hashCode => Object.hash(bulan, labaBersih);
}

/// Data Access Object for monthly profit and product sales reports.
class ReportDao {
  ReportDao({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<Database> get _db => _databaseHelper.database;

  /// Aggregates completed (`Selesai`) orders for [yearMonth] (`yyyy-MM`) by `tanggal_selesai`.
  Future<LaporanBulanan> getLaporanBulanan(String yearMonth) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseHelper.tablePesanan,
      where: 'status = ? AND tanggal_selesai LIKE ?',
      whereArgs: [StatusPesanan.selesai.label, '$yearMonth%'],
    );

    var totalUnit = 0;
    var totalJual = 0;
    var totalModal = 0;
    var totalBiaya = 0;
    var labaBersih = 0;

    for (final row in rows) {
      final pesanan = Pesanan.fromMap(row);
      final ringkasan = ProfitCalculator.hitungUntukPesanan(pesanan);
      totalUnit += pesanan.jumlah;
      totalJual += ringkasan.totalJual;
      totalModal += ringkasan.totalModal;
      totalBiaya += ringkasan.biayaPlatform;
      labaBersih += ringkasan.laba;
    }

    final terlaris = await getProdukTerlaris(yearMonth);

    return LaporanBulanan(
      bulan: yearMonth,
      jumlahPesananSelesai: rows.length,
      totalUnitTerjual: totalUnit,
      totalJual: totalJual,
      totalModal: totalModal,
      totalBiayaPlatform: totalBiaya,
      labaBersih: labaBersih,
      produkTerlaris: terlaris,
    );
  }

  /// Ranks products by `SUM(jumlah)` of `Selesai` orders in [yearMonth],
  /// sorted descending by units sold with product name ascending as tie-break.
  Future<List<ProdukTerlaris>> getProdukTerlaris(String yearMonth) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT
        p.produk_id,
        pr.nama AS nama_produk,
        SUM(p.jumlah) AS total_unit,
        COUNT(p.id) AS jumlah_pesanan
      FROM ${DatabaseHelper.tablePesanan} p
      INNER JOIN ${DatabaseHelper.tableProduk} pr ON pr.id = p.produk_id
      WHERE p.status = ? AND p.tanggal_selesai LIKE ?
      GROUP BY p.produk_id, pr.nama
      ORDER BY total_unit DESC, LOWER(pr.nama) ASC, pr.nama ASC
      ''',
      [StatusPesanan.selesai.label, '$yearMonth%'],
    );

    return rows
        .map(
          (row) => ProdukTerlaris(
            produkId: (row['produk_id'] as num).toInt(),
            namaProduk: row['nama_produk'] as String,
            totalUnitTerjual: (row['total_unit'] as num).toInt(),
            jumlahPesanan: (row['jumlah_pesanan'] as num).toInt(),
          ),
        )
        .toList(growable: false);
  }

  /// Aggregates available stock, active orders (`Dikemas` + `Dikirim`), and current-month net profit.
  Future<RingkasanDashboard> getRingkasanDashboard({String? yearMonth}) async {
    final activeMonth = (yearMonth != null && yearMonth.trim().isNotEmpty)
        ? yearMonth.trim()
        : DateFormatter.formatMonthKey(DateTime.now());

    final db = await _db;

    final stokRows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(stok), 0) AS total_stok,
        COUNT(id) AS jumlah_produk
      FROM ${DatabaseHelper.tableProduk}
    ''');
    final totalStok = (stokRows.first['total_stok'] as num).toInt();
    final jumlahProduk = (stokRows.first['jumlah_produk'] as num).toInt();

    final statusRows = await db.rawQuery(
      '''
      SELECT status, COUNT(id) AS jumlah
      FROM ${DatabaseHelper.tablePesanan}
      WHERE status IN (?, ?)
      GROUP BY status
      ''',
      [StatusPesanan.dikemas.label, StatusPesanan.dikirim.label],
    );

    var dikemas = 0;
    var dikirim = 0;
    for (final row in statusRows) {
      final status = row['status'] as String;
      final count = (row['jumlah'] as num).toInt();
      if (status == StatusPesanan.dikemas.label) {
        dikemas = count;
      } else if (status == StatusPesanan.dikirim.label) {
        dikirim = count;
      }
    }

    final laporanBulanIni = await getLaporanBulanan(activeMonth);

    return RingkasanDashboard(
      bulan: activeMonth,
      totalStokTersedia: totalStok,
      jumlahProduk: jumlahProduk,
      pesananAktif: dikemas + dikirim,
      pesananDikemas: dikemas,
      pesananDikirim: dikirim,
      labaBulanIni: laporanBulanIni.labaBersih,
      jumlahPesananSelesaiBulanIni: laporanBulanIni.jumlahPesananSelesai,
    );
  }

  /// Returns chronological monthly net profit points ending at [anchorMonth]
  /// using the exact same [getLaporanBulanan] aggregate (including 0 and negative values).
  Future<List<LabaBulananPoint>> getTrenLabaBulanan({
    required DateTime anchorMonth,
    int jumlahBulan = 6,
  }) async {
    if (jumlahBulan <= 0) {
      throw ArgumentError.value(
        jumlahBulan,
        'jumlahBulan',
        'Jumlah bulan harus lebih dari 0',
      );
    }

    final points = <LabaBulananPoint>[];
    for (var offset = jumlahBulan - 1; offset >= 0; offset--) {
      final monthDate = DateTime(anchorMonth.year, anchorMonth.month - offset);
      final monthKey = DateFormatter.formatMonthKey(monthDate);
      final laporan = await getLaporanBulanan(monthKey);
      points.add(
        LabaBulananPoint(bulan: monthKey, labaBersih: laporan.labaBersih),
      );
    }
    return List.unmodifiable(points);
  }
}

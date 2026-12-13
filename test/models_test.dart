import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/models/produk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Produk', () {
    test('round-trips toMap and fromMap with id', () {
      const produk = Produk(
        id: 7,
        nama: 'Kemeja Linen',
        hargaModal: 65000,
        hargaJual: 115000,
        stok: 14,
      );

      final map = produk.toMap();
      expect(map, {
        'id': 7,
        'nama': 'Kemeja Linen',
        'harga_modal': 65000,
        'harga_jual': 115000,
        'stok': 14,
      });

      final restored = Produk.fromMap(map);
      expect(restored, equals(produk));
    });

    test('omits null id in toMap and round-trips cleanly', () {
      const produk = Produk(
        nama: 'Kaos Polos',
        hargaModal: 25000,
        hargaJual: 50000,
        stok: 30,
      );

      final map = produk.toMap();
      expect(map.containsKey('id'), isFalse);
      expect(Produk.fromMap(map), equals(produk));
    });

    test('copyWith updates specified fields only', () {
      const produk = Produk(
        id: 1,
        nama: 'Produk A',
        hargaModal: 10000,
        hargaJual: 20000,
        stok: 5,
      );

      final updated = produk.copyWith(hargaJual: 25000, stok: 8);
      expect(updated.id, 1);
      expect(updated.nama, 'Produk A');
      expect(updated.hargaModal, 10000);
      expect(updated.hargaJual, 25000);
      expect(updated.stok, 8);
    });

    test('fromMap throws FormatException on invalid data', () {
      expect(
        () => Produk.fromMap({
          'id': 1,
          'nama': null,
          'harga_modal': 10000,
          'harga_jual': 20000,
          'stok': 5,
        }),
        throwsFormatException,
      );
    });
  });

  group('Pesanan & StatusPesanan', () {
    test('parses all valid StatusPesanan labels and rejects invalid ones', () {
      expect(StatusPesanan.fromString('Dikemas'), StatusPesanan.dikemas);
      expect(StatusPesanan.fromString('Dikirim'), StatusPesanan.dikirim);
      expect(StatusPesanan.fromString('Selesai'), StatusPesanan.selesai);
      expect(StatusPesanan.fromString('Retur'), StatusPesanan.retur);
      expect(() => StatusPesanan.fromString('Dibatalkan'), throwsArgumentError);
    });

    test('round-trips toMap and fromMap with tanggalSelesai', () {
      const pesanan = Pesanan(
        id: 12,
        produkId: 3,
        jumlah: 2,
        marketplace: 'Shopee',
        hargaModalSnapshot: 30000,
        hargaJualSnapshot: 50000,
        tanggalPesan: '2026-12-01',
        tanggalSelesai: '2026-12-05',
        status: StatusPesanan.selesai,
      );

      final map = pesanan.toMap();
      expect(map, {
        'id': 12,
        'produk_id': 3,
        'jumlah': 2,
        'marketplace': 'Shopee',
        'harga_modal_snapshot': 30000,
        'harga_jual_snapshot': 50000,
        'tanggal_pesan': '2026-12-01',
        'tanggal_selesai': '2026-12-05',
        'status': 'Selesai',
      });

      final restored = Pesanan.fromMap(map);
      expect(restored, equals(pesanan));
    });

    test('round-trips without id and with null tanggalSelesai', () {
      const pesanan = Pesanan(
        produkId: 4,
        jumlah: 1,
        marketplace: 'Tokopedia',
        hargaModalSnapshot: 40000,
        hargaJualSnapshot: 70000,
        tanggalPesan: '2026-12-13',
        status: StatusPesanan.dikemas,
      );

      final map = pesanan.toMap();
      expect(map.containsKey('id'), isFalse);
      expect(map['tanggal_selesai'], isNull);
      expect(Pesanan.fromMap(map), equals(pesanan));
    });

    test('copyWith can clear tanggalSelesai', () {
      const pesanan = Pesanan(
        id: 1,
        produkId: 2,
        jumlah: 1,
        marketplace: 'Lazada',
        hargaModalSnapshot: 10000,
        hargaJualSnapshot: 20000,
        tanggalPesan: '2026-12-01',
        tanggalSelesai: '2026-12-04',
        status: StatusPesanan.selesai,
      );

      final returned = pesanan.copyWith(
        status: StatusPesanan.retur,
        clearTanggalSelesai: true,
      );
      expect(returned.status, StatusPesanan.retur);
      expect(returned.tanggalSelesai, isNull);
    });

    test('fromMap throws FormatException on invalid data', () {
      expect(
        () => Pesanan.fromMap({
          'produk_id': 'invalid',
          'jumlah': 1,
          'marketplace': 'Shopee',
          'harga_modal_snapshot': 10000,
          'harga_jual_snapshot': 20000,
          'tanggal_pesan': '2026-12-13',
          'status': 'Dikemas',
        }),
        throwsFormatException,
      );
    });
  });
}

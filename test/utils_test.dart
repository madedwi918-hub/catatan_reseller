import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/utils/date_formatter.dart';
import 'package:catatan_reseller/utils/profit_calculator.dart';
import 'package:catatan_reseller/utils/rupiah_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RupiahFormatter', () {
    test('formats zero, positive, and negative amounts in IDR format', () {
      expect(RupiahFormatter.format(0), 'Rp0');
      expect(RupiahFormatter.format(1000), 'Rp1.000');
      expect(RupiahFormatter.format(24000), 'Rp24.000');
      expect(RupiahFormatter.format(1250000), 'Rp1.250.000');
      expect(RupiahFormatter.format(-1500), '-Rp1.500');
    });
  });

  group('DateFormatter', () {
    test('formats local date as yyyy-MM-dd and month key as yyyy-MM', () {
      final date = DateTime(2026, 12, 3);
      expect(DateFormatter.formatIsoDate(date), '2026-12-03');
      expect(DateFormatter.formatMonthKey(date), '2026-12');
    });
  });

  group('ProfitCalculator', () {
    test(
      'matches R1 example 1: 1 x 100000 modal 70000 -> biaya 6000, laba 24000',
      () {
        const pesanan = Pesanan(
          id: 1,
          produkId: 1,
          jumlah: 1,
          marketplace: 'Shopee',
          hargaModalSnapshot: 70000,
          hargaJualSnapshot: 100000,
          tanggalPesan: '2026-12-13',
          tanggalSelesai: '2026-12-13',
          status: StatusPesanan.selesai,
        );

        final ringkasan = ProfitCalculator.hitungUntukPesanan(pesanan);
        expect(ringkasan.totalJual, 100000);
        expect(ringkasan.totalModal, 70000);
        expect(ringkasan.biayaPlatform, 6000);
        expect(ringkasan.laba, 24000);
      },
    );

    test(
      'matches R1 example 2: 3 x 50000 modal 30000 -> biaya 8500, laba 51500',
      () {
        const pesanan = Pesanan(
          id: 2,
          produkId: 1,
          jumlah: 3,
          marketplace: 'Tokopedia',
          hargaModalSnapshot: 30000,
          hargaJualSnapshot: 50000,
          tanggalPesan: '2026-12-13',
          tanggalSelesai: '2026-12-13',
          status: StatusPesanan.selesai,
        );

        final ringkasan = ProfitCalculator.hitungUntukPesanan(pesanan);
        expect(ringkasan.totalJual, 150000);
        expect(ringkasan.totalModal, 90000);
        expect(ringkasan.biayaPlatform, 8500);
        expect(ringkasan.laba, 51500);
      },
    );

    test(
      'rounds 5% platform fee half-up to nearest rupiah across boundaries',
      () {
        expect(ProfitCalculator.hitungBiayaPlatform(1), 1000); // 0.05 -> 0
        expect(ProfitCalculator.hitungBiayaPlatform(9), 1000); // 0.45 -> 0
        expect(ProfitCalculator.hitungBiayaPlatform(10), 1001); // 0.50 -> 1
        expect(ProfitCalculator.hitungBiayaPlatform(1000), 1050); // 50.00 -> 50
        expect(ProfitCalculator.hitungBiayaPlatform(1009), 1050); // 50.45 -> 50
        expect(ProfitCalculator.hitungBiayaPlatform(1010), 1051); // 50.50 -> 51
        expect(ProfitCalculator.hitungBiayaPlatform(1011), 1051); // 50.55 -> 51
        expect(ProfitCalculator.hitungBiayaPlatform(1019), 1051); // 50.95 -> 51
        expect(ProfitCalculator.hitungBiayaPlatform(1020), 1051); // 51.00 -> 51
        expect(ProfitCalculator.hitungBiayaPersen(1010), 51);
        expect(
          () => ProfitCalculator.hitungBiayaPlatform(-1),
          throwsArgumentError,
        );
      },
    );

    test('preserves negative profit as-is without clamping', () {
      final labaSama = ProfitCalculator.hitungLaba(
        hargaModalSnapshot: 10000,
        hargaJualSnapshot: 10000,
        jumlah: 1,
        status: StatusPesanan.selesai,
      );
      expect(labaSama, -1500);

      final ringkasanRugi = ProfitCalculator.hitungRingkasan(
        hargaModalSnapshot: 20000,
        hargaJualSnapshot: 15000,
        jumlah: 2,
        status: StatusPesanan.selesai,
      );
      expect(ringkasanRugi.totalJual, 30000);
      expect(ringkasanRugi.totalModal, 40000);
      expect(ringkasanRugi.biayaPlatform, 2500);
      expect(ringkasanRugi.laba, -12500);
    });

    test('returns 0 profit when order status is Retur', () {
      const pesanan = Pesanan(
        id: 3,
        produkId: 1,
        jumlah: 2,
        marketplace: 'Lazada',
        hargaModalSnapshot: 30000,
        hargaJualSnapshot: 50000,
        tanggalPesan: '2026-12-13',
        status: StatusPesanan.retur,
      );

      expect(ProfitCalculator.hitungUntukPesanan(pesanan).laba, 0);
      expect(
        ProfitCalculator.hitungLaba(
          hargaModalSnapshot: 30000,
          hargaJualSnapshot: 50000,
          jumlah: 2,
          status: StatusPesanan.retur,
        ),
        0,
      );
    });
  });
}

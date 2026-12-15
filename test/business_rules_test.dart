import 'package:catatan_reseller/models/pesanan.dart';
import 'package:catatan_reseller/services/business_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pure Dart unit tests for UAS business rules (no widgets, no database).
void main() {
  group('BusinessRules - Ketentuan & Contoh Uji UAS', () {
    test(
      'Contoh uji 1: jual 1 produk Rp100.000, modal Rp70.000 -> biaya Rp6.000, laba Rp24.000',
      () {
        final hasil = BusinessRules.hitungRingkasan(
          hargaModalSnapshot: 70000,
          hargaJualSnapshot: 100000,
          jumlah: 1,
          status: StatusPesanan.selesai,
        );

        expect(hasil.totalJual, 100000);
        expect(hasil.totalModal, 70000);
        expect(hasil.biayaPlatform, 6000);
        expect(hasil.laba, 24000);
      },
    );

    test(
      'Contoh uji 2: jual 3 produk Rp50.000, modal Rp30.000 -> biaya Rp8.500, laba Rp51.500',
      () {
        final hasil = BusinessRules.hitungRingkasan(
          hargaModalSnapshot: 30000,
          hargaJualSnapshot: 50000,
          jumlah: 3,
          status: StatusPesanan.selesai,
        );

        expect(hasil.totalJual, 150000);
        expect(hasil.totalModal, 90000);
        expect(hasil.biayaPlatform, 8500);
        expect(hasil.laba, 51500);
      },
    );

    test('Contoh uji 3: pesanan 3 buah diretur -> laba Rp0', () {
      final hasil = BusinessRules.hitungRingkasan(
        hargaModalSnapshot: 30000,
        hargaJualSnapshot: 50000,
        jumlah: 3,
        status: StatusPesanan.retur,
      );

      expect(hasil.laba, 0);
    });

    test('Pembulatan biaya platform 5% ke rupiah terdekat + Rp1.000', () {
      expect(BusinessRules.platformFeePercent, 5);
      expect(BusinessRules.fixedPlatformFee, 1000);
      expect(BusinessRules.hitungBiayaPlatform(1009), 1050); // 50.45 -> 50
      expect(BusinessRules.hitungBiayaPlatform(1010), 1051); // 50.50 -> 51
    });

    test(
      'Laba negatif (rugi) dipertahankan apa adanya tanpa di-clamp ke 0',
      () {
        final laba = BusinessRules.hitungLaba(
          hargaModalSnapshot: 10000,
          hargaJualSnapshot: 10000,
          jumlah: 1,
          status: StatusPesanan.selesai,
        );

        expect(laba, -1500);
      },
    );

    test(
      'Aturan transisi status: Dikemas -> Dikirim -> Selesai, Retur dari ketiganya & terminal',
      () {
        expect(
          BusinessRules.isValidStatusTransition(
            StatusPesanan.dikemas,
            StatusPesanan.dikirim,
          ),
          isTrue,
        );
        expect(
          BusinessRules.isValidStatusTransition(
            StatusPesanan.dikirim,
            StatusPesanan.selesai,
          ),
          isTrue,
        );
        expect(
          BusinessRules.isValidStatusTransition(
            StatusPesanan.dikemas,
            StatusPesanan.selesai,
          ),
          isFalse,
        );
        expect(
          BusinessRules.isValidStatusTransition(
            StatusPesanan.selesai,
            StatusPesanan.retur,
          ),
          isTrue,
        );
        expect(
          BusinessRules.isValidStatusTransition(
            StatusPesanan.retur,
            StatusPesanan.retur,
          ),
          isFalse,
        );
        expect(BusinessRules.allowedNextStatuses(StatusPesanan.retur), isEmpty);
      },
    );
  });
}

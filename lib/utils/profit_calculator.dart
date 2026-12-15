import '../models/pesanan.dart';
import '../services/business_rules.dart';

export '../services/business_rules.dart' show RingkasanLabaPesanan;

/// Facade delegating profit and platform fee calculations to [BusinessRules].
class ProfitCalculator {
  ProfitCalculator._();

  static const int platformFeePercent = BusinessRules.platformFeePercent;
  static const int fixedPlatformFee = BusinessRules.fixedPlatformFee;

  static int hitungTotalJual({required int hargaJual, required int jumlah}) {
    return BusinessRules.hitungTotalJual(hargaJual: hargaJual, jumlah: jumlah);
  }

  static int hitungTotalModal({required int hargaModal, required int jumlah}) {
    return BusinessRules.hitungTotalModal(
      hargaModal: hargaModal,
      jumlah: jumlah,
    );
  }

  static int hitungBiayaPersen(int totalJual) {
    return BusinessRules.hitungBiayaPersen(totalJual);
  }

  static int hitungBiayaPlatform(int totalJual) {
    return BusinessRules.hitungBiayaPlatform(totalJual);
  }

  static RingkasanLabaPesanan hitungRingkasan({
    required int hargaModalSnapshot,
    required int hargaJualSnapshot,
    required int jumlah,
    StatusPesanan status = StatusPesanan.selesai,
  }) {
    return BusinessRules.hitungRingkasan(
      hargaModalSnapshot: hargaModalSnapshot,
      hargaJualSnapshot: hargaJualSnapshot,
      jumlah: jumlah,
      status: status,
    );
  }

  static int hitungLaba({
    required int hargaModalSnapshot,
    required int hargaJualSnapshot,
    required int jumlah,
    StatusPesanan status = StatusPesanan.selesai,
  }) {
    return BusinessRules.hitungLaba(
      hargaModalSnapshot: hargaModalSnapshot,
      hargaJualSnapshot: hargaJualSnapshot,
      jumlah: jumlah,
      status: status,
    );
  }

  static RingkasanLabaPesanan hitungUntukPesanan(Pesanan pesanan) {
    return BusinessRules.hitungUntukPesanan(pesanan);
  }
}

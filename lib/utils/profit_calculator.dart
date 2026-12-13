import '../models/pesanan.dart';

/// Breakdown of revenue, cost, platform fee, and net profit for an order.
class RingkasanLabaPesanan {
  const RingkasanLabaPesanan({
    required this.totalJual,
    required this.totalModal,
    required this.biayaPlatform,
    required this.laba,
  });

  final int totalJual;
  final int totalModal;
  final int biayaPlatform;
  final int laba;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RingkasanLabaPesanan &&
        other.totalJual == totalJual &&
        other.totalModal == totalModal &&
        other.biayaPlatform == biayaPlatform &&
        other.laba == laba;
  }

  @override
  int get hashCode => Object.hash(totalJual, totalModal, biayaPlatform, laba);
}

/// Utility for computing platform fees and net profit in integer rupiah.
class ProfitCalculator {
  ProfitCalculator._();

  static const int fixedPlatformFee = 1000;

  /// Computes total selling price (`hargaJual * jumlah`).
  static int hitungTotalJual({required int hargaJual, required int jumlah}) {
    return hargaJual * jumlah;
  }

  /// Computes total cost (`hargaModal * jumlah`).
  static int hitungTotalModal({required int hargaModal, required int jumlah}) {
    return hargaModal * jumlah;
  }

  /// Computes platform fee: 5% of [totalJual] rounded to nearest rupiah + Rp1.000.
  static int hitungBiayaPlatform(int totalJual) {
    if (totalJual < 0) {
      throw ArgumentError.value(totalJual, 'totalJual', 'Cannot be negative');
    }
    return (totalJual * 5 + 50) ~/ 100 + fixedPlatformFee;
  }

  /// Computes net profit (`totalJual - totalModal - biayaPlatform`), or `0` for `Retur`.
  static int hitungLaba({
    required int hargaModalSnapshot,
    required int hargaJualSnapshot,
    required int jumlah,
    StatusPesanan status = StatusPesanan.selesai,
  }) {
    if (status == StatusPesanan.retur) {
      return 0;
    }
    final totalJual = hitungTotalJual(
      hargaJual: hargaJualSnapshot,
      jumlah: jumlah,
    );
    final totalModal = hitungTotalModal(
      hargaModal: hargaModalSnapshot,
      jumlah: jumlah,
    );
    final biayaPlatform = hitungBiayaPlatform(totalJual);
    return totalJual - totalModal - biayaPlatform;
  }

  /// Computes full profit breakdown for a [Pesanan].
  static RingkasanLabaPesanan hitungUntukPesanan(Pesanan pesanan) {
    final totalJual = hitungTotalJual(
      hargaJual: pesanan.hargaJualSnapshot,
      jumlah: pesanan.jumlah,
    );
    final totalModal = hitungTotalModal(
      hargaModal: pesanan.hargaModalSnapshot,
      jumlah: pesanan.jumlah,
    );
    final biayaPlatform = hitungBiayaPlatform(totalJual);
    final laba = pesanan.status == StatusPesanan.retur
        ? 0
        : totalJual - totalModal - biayaPlatform;

    return RingkasanLabaPesanan(
      totalJual: totalJual,
      totalModal: totalModal,
      biayaPlatform: biayaPlatform,
      laba: laba,
    );
  }
}

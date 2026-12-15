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

/// Centralized pure-Dart business rules: tariff constants, profit calculation,
/// and order status transition rules (no Flutter/widget dependencies).
class BusinessRules {
  BusinessRules._();

  /// Platform fee percentage (5% of total selling price).
  static const int platformFeePercent = 5;

  /// Fixed platform fee per order in integer rupiah (Rp1.000).
  static const int fixedPlatformFee = 1000;

  /// Computes total selling price (`hargaJual * jumlah`).
  static int hitungTotalJual({required int hargaJual, required int jumlah}) {
    if (hargaJual < 0) {
      throw ArgumentError.value(hargaJual, 'hargaJual', 'Cannot be negative');
    }
    if (jumlah < 0) {
      throw ArgumentError.value(jumlah, 'jumlah', 'Cannot be negative');
    }
    return hargaJual * jumlah;
  }

  /// Computes total cost (`hargaModal * jumlah`).
  static int hitungTotalModal({required int hargaModal, required int jumlah}) {
    if (hargaModal < 0) {
      throw ArgumentError.value(hargaModal, 'hargaModal', 'Cannot be negative');
    }
    if (jumlah < 0) {
      throw ArgumentError.value(jumlah, 'jumlah', 'Cannot be negative');
    }
    return hargaModal * jumlah;
  }

  /// Computes percentage portion of platform fee rounded half-up to nearest rupiah.
  static int hitungBiayaPersen(int totalJual) {
    if (totalJual < 0) {
      throw ArgumentError.value(totalJual, 'totalJual', 'Cannot be negative');
    }
    return (totalJual * platformFeePercent + 50) ~/ 100;
  }

  /// Computes platform fee: `platformFeePercent`% rounded half-up + `fixedPlatformFee`.
  static int hitungBiayaPlatform(int totalJual) {
    return hitungBiayaPersen(totalJual) + fixedPlatformFee;
  }

  /// Computes full breakdown (`totalJual`, `totalModal`, `biayaPlatform`, `laba`).
  static RingkasanLabaPesanan hitungRingkasan({
    required int hargaModalSnapshot,
    required int hargaJualSnapshot,
    required int jumlah,
    StatusPesanan status = StatusPesanan.selesai,
  }) {
    final totalJual = hitungTotalJual(
      hargaJual: hargaJualSnapshot,
      jumlah: jumlah,
    );
    final totalModal = hitungTotalModal(
      hargaModal: hargaModalSnapshot,
      jumlah: jumlah,
    );
    final biayaPlatform = hitungBiayaPlatform(totalJual);
    final laba = status == StatusPesanan.retur
        ? 0
        : totalJual - totalModal - biayaPlatform;

    return RingkasanLabaPesanan(
      totalJual: totalJual,
      totalModal: totalModal,
      biayaPlatform: biayaPlatform,
      laba: laba,
    );
  }

  /// Computes net profit (`totalJual - totalModal - biayaPlatform`), or `0` for `Retur`.
  static int hitungLaba({
    required int hargaModalSnapshot,
    required int hargaJualSnapshot,
    required int jumlah,
    StatusPesanan status = StatusPesanan.selesai,
  }) {
    return hitungRingkasan(
      hargaModalSnapshot: hargaModalSnapshot,
      hargaJualSnapshot: hargaJualSnapshot,
      jumlah: jumlah,
      status: status,
    ).laba;
  }

  /// Computes full profit breakdown for a [Pesanan].
  static RingkasanLabaPesanan hitungUntukPesanan(Pesanan pesanan) {
    return hitungRingkasan(
      hargaModalSnapshot: pesanan.hargaModalSnapshot,
      hargaJualSnapshot: pesanan.hargaJualSnapshot,
      jumlah: pesanan.jumlah,
      status: pesanan.status,
    );
  }

  /// Returns `true` if transitioning an order from [dari] to [ke] is allowed.
  static bool isValidStatusTransition(StatusPesanan dari, StatusPesanan ke) {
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
}

/// Allowed order statuses matching the `pesanan.status` CHECK constraint.
enum StatusPesanan {
  dikemas('Dikemas'),
  dikirim('Dikirim'),
  selesai('Selesai'),
  retur('Retur');

  const StatusPesanan(this.label);

  /// Exact string persisted in SQLite and displayed in UI.
  final String label;

  /// Parses a persisted status string into [StatusPesanan].
  static StatusPesanan fromString(String value) {
    for (final status in StatusPesanan.values) {
      if (status.label == value) {
        return status;
      }
    }
    throw ArgumentError.value(value, 'status', 'Invalid StatusPesanan');
  }
}

/// Model representing an order row in the `pesanan` SQLite table.
class Pesanan {
  const Pesanan({
    this.id,
    required this.produkId,
    required this.jumlah,
    required this.marketplace,
    required this.hargaModalSnapshot,
    required this.hargaJualSnapshot,
    required this.tanggalPesan,
    this.tanggalSelesai,
    required this.status,
  });

  /// Creates a [Pesanan] instance from a SQLite row map.
  factory Pesanan.fromMap(Map<String, Object?> map) {
    final produkId = map['produk_id'];
    final jumlah = map['jumlah'];
    final marketplace = map['marketplace'];
    final hargaModalSnapshot = map['harga_modal_snapshot'];
    final hargaJualSnapshot = map['harga_jual_snapshot'];
    final tanggalPesan = map['tanggal_pesan'];
    final tanggalSelesai = map['tanggal_selesai'];
    final statusRaw = map['status'];

    if (produkId is! num ||
        jumlah is! num ||
        marketplace is! String ||
        hargaModalSnapshot is! num ||
        hargaJualSnapshot is! num ||
        tanggalPesan is! String ||
        (tanggalSelesai != null && tanggalSelesai is! String) ||
        statusRaw is! String) {
      throw FormatException('Invalid Pesanan map: $map');
    }

    final rawId = map['id'];
    if (rawId != null && rawId is! num) {
      throw FormatException('Invalid Pesanan id: $rawId');
    }

    return Pesanan(
      id: rawId is num ? rawId.toInt() : null,
      produkId: produkId.toInt(),
      jumlah: jumlah.toInt(),
      marketplace: marketplace,
      hargaModalSnapshot: hargaModalSnapshot.toInt(),
      hargaJualSnapshot: hargaJualSnapshot.toInt(),
      tanggalPesan: tanggalPesan,
      tanggalSelesai: tanggalSelesai as String?,
      status: StatusPesanan.fromString(statusRaw),
    );
  }

  /// Creates a [Pesanan] instance from a JSON map.
  factory Pesanan.fromJson(Map<String, dynamic> json) {
    return Pesanan.fromMap(json);
  }

  final int? id;
  final int produkId;
  final int jumlah;
  final String marketplace;
  final int hargaModalSnapshot;
  final int hargaJualSnapshot;
  final String tanggalPesan;
  final String? tanggalSelesai;
  final StatusPesanan status;

  /// Converts this [Pesanan] into a SQLite column map.
  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'produk_id': produkId,
      'jumlah': jumlah,
      'marketplace': marketplace,
      'harga_modal_snapshot': hargaModalSnapshot,
      'harga_jual_snapshot': hargaJualSnapshot,
      'tanggal_pesan': tanggalPesan,
      'tanggal_selesai': tanggalSelesai,
      'status': status.label,
    };
  }

  /// Converts this [Pesanan] into a JSON map matching the database schema.
  Map<String, dynamic> toJson() {
    return Map<String, dynamic>.from(toMap());
  }

  /// Returns a copy of this [Pesanan] with overridden fields.
  Pesanan copyWith({
    int? id,
    int? produkId,
    int? jumlah,
    String? marketplace,
    int? hargaModalSnapshot,
    int? hargaJualSnapshot,
    String? tanggalPesan,
    String? tanggalSelesai,
    bool clearTanggalSelesai = false,
    StatusPesanan? status,
  }) {
    return Pesanan(
      id: id ?? this.id,
      produkId: produkId ?? this.produkId,
      jumlah: jumlah ?? this.jumlah,
      marketplace: marketplace ?? this.marketplace,
      hargaModalSnapshot: hargaModalSnapshot ?? this.hargaModalSnapshot,
      hargaJualSnapshot: hargaJualSnapshot ?? this.hargaJualSnapshot,
      tanggalPesan: tanggalPesan ?? this.tanggalPesan,
      tanggalSelesai: clearTanggalSelesai
          ? null
          : (tanggalSelesai ?? this.tanggalSelesai),
      status: status ?? this.status,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Pesanan &&
        other.id == id &&
        other.produkId == produkId &&
        other.jumlah == jumlah &&
        other.marketplace == marketplace &&
        other.hargaModalSnapshot == hargaModalSnapshot &&
        other.hargaJualSnapshot == hargaJualSnapshot &&
        other.tanggalPesan == tanggalPesan &&
        other.tanggalSelesai == tanggalSelesai &&
        other.status == status;
  }

  @override
  int get hashCode => Object.hash(
    id,
    produkId,
    jumlah,
    marketplace,
    hargaModalSnapshot,
    hargaJualSnapshot,
    tanggalPesan,
    tanggalSelesai,
    status,
  );

  @override
  String toString() {
    return 'Pesanan(id: $id, produkId: $produkId, jumlah: $jumlah, marketplace: $marketplace, status: ${status.label})';
  }
}

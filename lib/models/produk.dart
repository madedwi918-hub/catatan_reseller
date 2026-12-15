/// Model representing a product row in the `produk` SQLite table.
class Produk {
  const Produk({
    this.id,
    required this.nama,
    required this.hargaModal,
    required this.hargaJual,
    required this.stok,
  });

  /// Creates a [Produk] instance from a SQLite row map.
  factory Produk.fromMap(Map<String, Object?> map) {
    final nama = map['nama'];
    final hargaModal = map['harga_modal'];
    final hargaJual = map['harga_jual'];
    final stok = map['stok'];

    if (nama is! String ||
        hargaModal is! num ||
        hargaJual is! num ||
        stok is! num) {
      throw FormatException('Invalid Produk map: $map');
    }

    final rawId = map['id'];
    if (rawId != null && rawId is! num) {
      throw FormatException('Invalid Produk id: $rawId');
    }

    return Produk(
      id: rawId is num ? rawId.toInt() : null,
      nama: nama,
      hargaModal: hargaModal.toInt(),
      hargaJual: hargaJual.toInt(),
      stok: stok.toInt(),
    );
  }

  /// Creates a [Produk] instance from a JSON map.
  factory Produk.fromJson(Map<String, dynamic> json) {
    return Produk.fromMap(json);
  }

  final int? id;
  final String nama;
  final int hargaModal;
  final int hargaJual;
  final int stok;

  /// Converts this [Produk] into a SQLite column map.
  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'nama': nama,
      'harga_modal': hargaModal,
      'harga_jual': hargaJual,
      'stok': stok,
    };
  }

  /// Converts this [Produk] into a JSON map matching the database schema.
  Map<String, dynamic> toJson() {
    return Map<String, dynamic>.from(toMap());
  }

  /// Returns a copy of this [Produk] with overridden fields.
  Produk copyWith({
    int? id,
    String? nama,
    int? hargaModal,
    int? hargaJual,
    int? stok,
  }) {
    return Produk(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      hargaModal: hargaModal ?? this.hargaModal,
      hargaJual: hargaJual ?? this.hargaJual,
      stok: stok ?? this.stok,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Produk &&
        other.id == id &&
        other.nama == nama &&
        other.hargaModal == hargaModal &&
        other.hargaJual == hargaJual &&
        other.stok == stok;
  }

  @override
  int get hashCode => Object.hash(id, nama, hargaModal, hargaJual, stok);

  @override
  String toString() {
    return 'Produk(id: $id, nama: $nama, hargaModal: $hargaModal, hargaJual: $hargaJual, stok: $stok)';
  }
}

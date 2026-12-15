import '../database/pesanan_dao.dart';
import '../models/pesanan.dart';
import 'business_rules.dart';

/// Service layer for order operations, decoupling presentation from [PesananDao].
class PesananService {
  PesananService({PesananDao? dao}) : _dao = dao ?? PesananDao();

  final PesananDao _dao;

  Future<List<PesananDetail>> getAllWithProduk({StatusPesanan? status}) {
    return _dao.getAllWithProduk(status: status);
  }

  Future<PesananDetail?> getDetailById(int id) {
    return _dao.getDetailById(id);
  }

  Future<int> createPesanan({
    required int produkId,
    required int jumlah,
    required String marketplace,
    String? tanggalPesan,
  }) {
    return _dao.createPesanan(
      produkId: produkId,
      jumlah: jumlah,
      marketplace: marketplace,
      tanggalPesan: tanggalPesan,
    );
  }

  Future<void> updateStatus({
    required int pesananId,
    required StatusPesanan statusBaru,
    String? tanggalSelesai,
  }) {
    return _dao.updateStatus(
      pesananId: pesananId,
      statusBaru: statusBaru,
      tanggalSelesai: tanggalSelesai,
    );
  }

  List<StatusPesanan> allowedNextStatuses(StatusPesanan current) {
    return BusinessRules.allowedNextStatuses(current);
  }

  RingkasanLabaPesanan hitungEstimasi({
    required int hargaModal,
    required int hargaJual,
    required int jumlah,
  }) {
    return BusinessRules.hitungRingkasan(
      hargaModalSnapshot: hargaModal,
      hargaJualSnapshot: hargaJual,
      jumlah: jumlah,
      status: StatusPesanan.selesai,
    );
  }
}

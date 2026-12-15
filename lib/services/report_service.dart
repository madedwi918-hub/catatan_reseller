import '../database/report_dao.dart';

/// Service layer for dashboard and monthly report aggregates.
class ReportService {
  ReportService({ReportDao? dao}) : _dao = dao ?? ReportDao();

  final ReportDao _dao;

  Future<LaporanBulanan> getLaporanBulanan(String yearMonth) {
    return _dao.getLaporanBulanan(yearMonth);
  }

  Future<List<ProdukTerlaris>> getProdukTerlaris(String yearMonth) {
    return _dao.getProdukTerlaris(yearMonth);
  }

  Future<RingkasanDashboard> getRingkasanDashboard({String? yearMonth}) {
    return _dao.getRingkasanDashboard(yearMonth: yearMonth);
  }

  Future<List<LabaBulananPoint>> getTrenLabaBulanan({
    required DateTime anchorMonth,
    int jumlahBulan = 6,
  }) {
    return _dao.getTrenLabaBulanan(
      anchorMonth: anchorMonth,
      jumlahBulan: jumlahBulan,
    );
  }
}

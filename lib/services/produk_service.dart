import '../database/produk_dao.dart';
import '../models/produk.dart';

/// Service layer for product operations, decoupling presentation from [ProdukDao].
class ProdukService {
  ProdukService({ProdukDao? dao}) : _dao = dao ?? ProdukDao();

  final ProdukDao _dao;

  Future<List<Produk>> getAll({String? query}) {
    return _dao.getAll(query: query);
  }

  Future<List<Produk>> searchByName(String keyword) {
    return _dao.searchByName(keyword);
  }

  Future<Produk?> getById(int id) {
    return _dao.getById(id);
  }

  Future<int> create(Produk produk) {
    return _dao.insert(produk);
  }

  Future<int> update(Produk produk) {
    return _dao.update(produk);
  }

  Future<bool> hasRiwayatPesanan(int produkId) {
    return _dao.hasRiwayatPesanan(produkId);
  }

  Future<int> delete(int id) {
    return _dao.delete(id);
  }
}

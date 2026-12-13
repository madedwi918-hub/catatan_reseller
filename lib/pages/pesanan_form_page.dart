import 'package:flutter/material.dart';

import '../database/pesanan_dao.dart';
import '../database/produk_dao.dart';
import '../models/produk.dart';
import '../utils/profit_calculator.dart';
import '../utils/rupiah_formatter.dart';
import '../widgets/state_views.dart';

/// Form page for recording a new order with product selection, stock validation,
/// marketplace input, and real-time platform fee and profit estimation.
class PesananFormPage extends StatefulWidget {
  const PesananFormPage({super.key, this.produkDao, this.pesananDao});

  final ProdukDao? produkDao;
  final PesananDao? pesananDao;

  @override
  State<PesananFormPage> createState() => _PesananFormPageState();
}

class _PesananFormPageState extends State<PesananFormPage> {
  static const List<String> _marketplacePresets = [
    'Shopee',
    'Tokopedia',
    'TikTok Shop',
    'Lazada',
  ];

  final _formKey = GlobalKey<FormState>();
  final _jumlahController = TextEditingController(text: '1');
  final _marketplaceController = TextEditingController();

  late final ProdukDao _produkDao;
  late final PesananDao _pesananDao;

  List<Produk> _produkList = const [];
  int? _selectedProdukId;
  bool _isLoadingProduk = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _produkDao = widget.produkDao ?? ProdukDao();
    _pesananDao = widget.pesananDao ?? PesananDao();
    _loadProduk();
  }

  @override
  void dispose() {
    _jumlahController.dispose();
    _marketplaceController.dispose();
    super.dispose();
  }

  Produk? get _selectedProduk {
    final id = _selectedProdukId;
    if (id == null) return null;
    for (final produk in _produkList) {
      if (produk.id == id) return produk;
    }
    return null;
  }

  Future<void> _loadProduk() async {
    setState(() {
      _isLoadingProduk = true;
      _loadError = null;
    });

    try {
      final list = await _produkDao.getAll();
      if (!mounted) return;
      setState(() {
        _produkList = list;
        if (_selectedProdukId != null &&
            !list.any((p) => p.id == _selectedProdukId)) {
          _selectedProdukId = null;
        }
        _isLoadingProduk = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingProduk = false;
        _loadError = 'Gagal memuat daftar produk: $error';
      });
    }
  }

  String? _validateProduk(int? value) {
    if (value == null) {
      return 'Produk wajib dipilih';
    }
    final produk = _selectedProduk;
    if (produk == null) {
      return 'Produk tidak ditemukan';
    }
    if (produk.stok <= 0) {
      return 'Stok produk habis';
    }
    return null;
  }

  String? _validateJumlah(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Jumlah wajib diisi';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return 'Jumlah harus berupa angka bulat';
    }
    if (parsed <= 0) {
      return 'Jumlah harus lebih dari 0';
    }
    final produk = _selectedProduk;
    if (produk != null && parsed > produk.stok) {
      return 'Jumlah melebihi stok tersedia (${produk.stok})';
    }
    return null;
  }

  String? _validateMarketplace(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Nama marketplace wajib diisi';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final produkId = _selectedProdukId;
    if (produkId == null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      await _pesananDao.createPesanan(
        produkId: produkId,
        jumlah: int.parse(_jumlahController.text.trim()),
        marketplace: _marketplaceController.text.trim(),
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on PesananException catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      await _loadProduk();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mencatat pesanan: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catat Pesanan')),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoadingProduk) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Memuat daftar produk...'),
          ],
        ),
      );
    }

    if (_loadError != null) {
      return ErrorStateView(message: _loadError!, onRetry: _loadProduk);
    }

    if (_produkList.isEmpty) {
      return const EmptyStateView(
        icon: Icons.inventory_2_outlined,
        title: 'Belum ada produk',
        description:
            'Tambahkan minimal satu produk di tab Produk sebelum mencatat pesanan.',
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<int>(
                      key: const Key('pesanan_produk_dropdown'),
                      initialValue: _selectedProdukId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pilih Produk',
                      ),
                      items: _produkList
                          .map(
                            (produk) => DropdownMenuItem<int>(
                              value: produk.id,
                              child: Text(
                                '${produk.nama} (Stok: ${produk.stok})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: _isSaving
                          ? null
                          : (value) {
                              setState(() {
                                _selectedProdukId = value;
                              });
                            },
                      validator: _validateProduk,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('pesanan_jumlah_field'),
                      controller: _jumlahController,
                      enabled: !_isSaving,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Jumlah Unit',
                        hintText: 'Contoh: 2',
                        helperText: _selectedProduk != null
                            ? 'Stok tersedia: ${_selectedProduk!.stok} unit'
                            : null,
                      ),
                      validator: _validateJumlah,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('pesanan_marketplace_field'),
                      controller: _marketplaceController,
                      enabled: !_isSaving,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Nama Marketplace',
                        hintText: 'Contoh: Shopee, Tokopedia',
                      ),
                      validator: _validateMarketplace,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _marketplacePresets
                          .map(
                            (name) => ChoiceChip(
                              label: Text(name),
                              selected:
                                  _marketplaceController.text.trim() == name,
                              onSelected: _isSaving
                                  ? null
                                  : (_) {
                                      setState(() {
                                        _marketplaceController.text = name;
                                      });
                                    },
                            ),
                          )
                          .toList(growable: false),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _buildEstimasiCard(context),
          const SizedBox(height: 18),
          FilledButton(
            key: const Key('pesanan_submit_button'),
            onPressed: _isSaving ? null : _submit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: _isSaving
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text('Menyimpan...'),
                      ],
                    )
                  : const Text('Simpan Pesanan'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEstimasiCard(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final produk = _selectedProduk;
    final jumlah = int.tryParse(_jumlahController.text.trim());
    final hasValidPreview = produk != null && jumlah != null && jumlah > 0;

    int? totalJual;
    int? totalModal;
    int? biayaPlatform;
    int? estimasiLaba;

    if (hasValidPreview) {
      totalJual = ProfitCalculator.hitungTotalJual(
        hargaJual: produk.hargaJual,
        jumlah: jumlah,
      );
      totalModal = ProfitCalculator.hitungTotalModal(
        hargaModal: produk.hargaModal,
        jumlah: jumlah,
      );
      biayaPlatform = ProfitCalculator.hitungBiayaPlatform(totalJual);
      estimasiLaba = totalJual - totalModal - biayaPlatform;
    }

    return Card(
      key: const Key('pesanan_estimasi_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Estimasi Biaya & Laba',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            if (!hasValidPreview)
              Text(
                'Pilih produk dan masukkan jumlah valid untuk melihat estimasi biaya platform dan laba bersih.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              _EstimasiRow(
                label: 'Total Harga Jual',
                value: RupiahFormatter.format(totalJual!),
              ),
              const SizedBox(height: 6),
              _EstimasiRow(
                label: 'Total Harga Modal',
                value: RupiahFormatter.format(totalModal!),
              ),
              const SizedBox(height: 6),
              _EstimasiRow(
                label: 'Biaya Platform (5% + Rp1.000)',
                value: RupiahFormatter.format(biayaPlatform!),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(),
              ),
              _EstimasiRow(
                label: 'Estimasi Laba Bersih',
                value: RupiahFormatter.format(estimasiLaba!),
                bold: true,
                valueColor: estimasiLaba < 0
                    ? colorScheme.error
                    : colorScheme.primary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EstimasiRow extends StatelessWidget {
  const _EstimasiRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = bold
        ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)
        : theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          );
    final valueStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
      color: valueColor ?? theme.colorScheme.onSurface,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: labelStyle)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(value, textAlign: TextAlign.end, style: valueStyle),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../database/produk_dao.dart';
import '../models/produk.dart';
import '../providers/produk_provider.dart';
import '../services/produk_service.dart';

/// Form page for creating a new [Produk] or editing an existing one.
class ProdukFormPage extends StatelessWidget {
  const ProdukFormPage({super.key, this.produk, this.dao});

  final Produk? produk;
  final ProdukDao? dao;

  bool get isEditMode => produk != null;

  @override
  Widget build(BuildContext context) {
    final existingProvider = Provider.of<ProdukProvider?>(
      context,
      listen: false,
    );
    final useExisting = existingProvider != null && dao == null;

    if (useExisting) {
      return _ProdukFormContent(produk: produk);
    }

    return ChangeNotifierProvider<ProdukProvider>(
      create: (_) => ProdukProvider(produkService: ProdukService(dao: dao)),
      child: _ProdukFormContent(produk: produk),
    );
  }
}

class _ProdukFormContent extends StatefulWidget {
  const _ProdukFormContent({this.produk});

  final Produk? produk;

  bool get isEditMode => produk != null;

  @override
  State<_ProdukFormContent> createState() => _ProdukFormContentState();
}

class _ProdukFormContentState extends State<_ProdukFormContent> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _hargaModalController;
  late final TextEditingController _hargaJualController;
  late final TextEditingController _stokController;

  @override
  void initState() {
    super.initState();
    final existing = widget.produk;
    _namaController = TextEditingController(text: existing?.nama ?? '');
    _hargaModalController = TextEditingController(
      text: existing != null ? '${existing.hargaModal}' : '',
    );
    _hargaJualController = TextEditingController(
      text: existing != null ? '${existing.hargaJual}' : '',
    );
    _stokController = TextEditingController(
      text: existing != null ? '${existing.stok}' : '',
    );
  }

  @override
  void dispose() {
    _namaController.dispose();
    _hargaModalController.dispose();
    _hargaJualController.dispose();
    _stokController.dispose();
    super.dispose();
  }

  String? _validateNama(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Nama produk wajib diisi';
    }
    return null;
  }

  String? _validateNonNegativeInt(String? value, {required String fieldLabel}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '$fieldLabel wajib diisi';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return '$fieldLabel harus berupa angka bulat';
    }
    if (parsed < 0) {
      return '$fieldLabel tidak boleh negatif';
    }
    return null;
  }

  String? _validatePositiveInt(String? value, {required String fieldLabel}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '$fieldLabel wajib diisi';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return '$fieldLabel harus berupa angka bulat';
    }
    if (parsed <= 0) {
      return '$fieldLabel harus lebih dari 0';
    }
    return null;
  }

  Future<void> _submit() async {
    final provider = context.read<ProdukProvider>();
    if (provider.isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    try {
      final produk = Produk(
        id: widget.produk?.id,
        nama: _namaController.text.trim(),
        hargaModal: int.parse(_hargaModalController.text.trim()),
        hargaJual: int.parse(_hargaJualController.text.trim()),
        stok: int.parse(_stokController.text.trim()),
      );

      if (widget.isEditMode) {
        await provider.updateProduk(produk);
      } else {
        await provider.addProduk(produk);
      }

      if (!mounted) return;
      if (GoRouter.maybeOf(context) != null) {
        context.pop(true);
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan produk: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSaving = context.select<ProdukProvider, bool>(
      (provider) => provider.isSubmitting,
    );
    final title = widget.isEditMode ? 'Edit Produk' : 'Tambah Produk';
    final submitLabel = widget.isEditMode
        ? 'Simpan Perubahan'
        : 'Simpan Produk';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    key: const Key('produk_nama_field'),
                    controller: _namaController,
                    enabled: !isSaving,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nama Produk',
                      hintText: 'Contoh: Kaos Polos Hitam',
                    ),
                    validator: _validateNama,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('produk_harga_modal_field'),
                    controller: _hargaModalController,
                    enabled: !isSaving,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Harga Modal (Rp)',
                      hintText: 'Contoh: 50000',
                    ),
                    validator: (value) => _validateNonNegativeInt(
                      value,
                      fieldLabel: 'Harga modal',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('produk_harga_jual_field'),
                    controller: _hargaJualController,
                    enabled: !isSaving,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Harga Jual (Rp)',
                      hintText: 'Contoh: 85000',
                    ),
                    validator: (value) =>
                        _validatePositiveInt(value, fieldLabel: 'Harga jual'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('produk_stok_field'),
                    controller: _stokController,
                    enabled: !isSaving,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      labelText: 'Stok',
                      hintText: 'Contoh: 10',
                    ),
                    validator: (value) =>
                        _validateNonNegativeInt(value, fieldLabel: 'Stok'),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('produk_submit_button'),
                    onPressed: isSaving ? null : _submit,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: isSaving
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
                          : Text(submitLabel),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

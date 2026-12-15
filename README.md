# Catatan Penjualan Reseller Online
2401010045 | Ni Made Dwi Armitha Sari

Aplikasi Flutter (Material 3, offline, SQLite lokal) untuk mencatat produk, pesanan marketplace, status pengiriman/retur, laporan laba bersih bulanan, produk terlaris, serta grafik tren laba bulanan.

## Fitur Utama

1. **Dashboard**
   - Menampilkan ringkasan **Laba Bersih Bulan Ini** (khusus pesanan `Selesai`), **Stok Tersedia** (`SUM(stok)`), dan **Pesanan Aktif** (`Dikemas` + `Dikirim`) langsung dari database SQLite.
   - Refresh otomatis saat tab dibuka dan mendukung *pull-to-refresh*.
2. **Produk**
   - Tambah, edit, lihat, cari berdasarkan nama (*case-insensitive*), dan hapus produk.
   - Validasi input (nama wajib, harga modal `>= 0`, harga jual `> 0`, stok `>= 0`) serta anti *double submit*.
   - Dialog konfirmasi hapus dan proteksi riwayat: produk yang sudah memiliki riwayat pesanan tidak dapat dihapus.
3. **Pesanan**
   - Catat pesanan (pilih produk, jumlah unit, nama marketplace) dengan estimasi biaya platform dan laba bersih secara *real-time*.
   - Cek stok dan pengurangan stok dilakukan secara **atomik** di dalam transaksi SQLite; menyimpan *snapshot* `harga_modal` dan `harga_jual` saat pesanan dibuat sehingga perubahan harga master tidak mengubah transaksi lama.
   - Filter status (`Semua`, `Dikemas`, `Dikirim`, `Selesai`, `Retur`) dan halaman detail rincian biaya/laba.
   - Transisi status tervalidasi dengan dialog konfirmasi: `Dikemas -> Dikirim -> Selesai`; `Retur` diizinkan dari `Dikemas`, `Dikirim`, atau `Selesai` dan bersifat final (terminal), mengembalikan stok tepat satu kali secara atomik serta mengubah laba pesanan menjadi `Rp0`.
4. **Laporan & Grafik Laba Bulanan (Bonus)**
   - Pemilih bulan (`<` / `>`) untuk melihat laba bersih bulanan berdasarkan `tanggal_selesai` khusus status `Selesai` (pesanan `Selesai` yang kemudian diretur otomatis keluar dari laporan bulan penyelesaian).
   - Peringkat **Produk Terlaris** berdasarkan total unit terjual (`SUM(jumlah)` menurun, nama produk naik sebagai *tie-break*).
   - **Grafik Laba Bulanan** (6 bulan terakhir) menggunakan agregat yang sama dengan laporan, mendukung nilai positif, nol (`Rp0`), dan negatif (`-Rp...`).

## Aturan Perhitungan

- **Total Jual** = `harga_jual_snapshot * jumlah`
- **Total Modal** = `harga_modal_snapshot * jumlah`
- **Biaya Platform** = `5%` dari Total Jual (dibulatkan ke rupiah terdekat: `(totalJual * 5 + 50) ~/ 100`) + `Rp1.000`
- **Laba Bersih** = `Total Jual - Total Modal - Biaya Platform` (`0` untuk status `Retur`; laba negatif ditampilkan apa adanya)

## Struktur Folder

- `lib/theme/` — `AppTheme` Material 3 terpusat (`#2563EB`, `#F8FAFC`, `#FFFFFF`, `#0F172A`)
- `lib/models/` — Model `Produk` dan `Pesanan` (`toMap` / `fromMap`)
- `lib/database/` — `DatabaseHelper` (singleton SQLite v1 + `PRAGMA foreign_keys = ON`), `ProdukDao`, `PesananDao`, `ReportDao`
- `lib/pages/` — `MainNavigationPage`, `DashboardPage`, `ProdukPage`, `ProdukFormPage`, `PesananPage`, `PesananFormPage`, `PesananDetailPage`, `LaporanPage`
- `lib/widgets/` — `EmptyStateView`, `ErrorStateView`, `MonthlyProfitChart`
- `lib/utils/` — `RupiahFormatter`, `DateFormatter`, `ProfitCalculator`
- `test/` — Unit test & widget test menyeluruh (F1–Q1)
- `integration_test/` — `app_flow_test.dart`: pengujian integrasi alur utama di emulator Android


## Cara Menjalankan

### Prasyarat
- Flutter SDK (teruji pada Flutter `3.41.9` / Dart `3.11.5`)
- Emulator atau perangkat Android untuk demo perangkat

### Instalasi & Menjalankan Aplikasi
```bash
flutter pub get
flutter run
```

### Menjalankan Analisis & Pengujian
```bash
dart format lib test
flutter analyze
flutter test
flutter test integration_test -d emulator-5554
```

## Ringkasan Pengujian Otomatis

| Tahap | Cakupan | Status |
| :--- | :--- | :--- |
| **F1** | `AppTheme` Material 3, 4 tab navigasi, uji viewport sempit `320x480` | LULUS (`flutter test`) |
| **F2** | `DatabaseHelper` singleton, v1, FK aktif, `CHECK`, `ON DELETE RESTRICT`, persistensi tutup/buka | LULUS (`flutter test`) |
| **F3** | Round-trip `Produk` & `Pesanan`, format rupiah/tanggal, kalkulasi laba | LULUS (`flutter test`) |
| **P1/P2** | `ProdukDao` & UI CRUD, validasi input, pencarian, dialog hapus & proteksi riwayat | LULUS (`flutter test`) |
| **O1/O2/O3** | Transaksi stok atomik, rollback, snapshot harga, estimasi, transisi status & retur 1x | LULUS (`flutter test`) |
| **R1/R2/R3** | Contoh soal & pembulatan, laba negatif, laporan bulanan, produk terlaris, Dashboard | LULUS (`flutter test`) |
| **B1** | Grafik laba 6 bulan (positif, nol, negatif) konsisten dengan laporan | LULUS (`flutter test`) |
| **Q1** | Regresi end-to-end + simulasi restart database, `flutter analyze`, seluruh test suite (69 test) | LULUS (`flutter test`) |
| **Demo Android** | Pengujian langsung pada emulator Android Medium Phone API 37.0 (Android 17), data contoh soal | LULUS (demo manual) |

## Hasil Demo Android (Aktual)

Perangkat: Android Emulator Medium Phone API 37.0 (Android 17), dijalankan dengan `flutter run`.

| Skenario | Hasil aktual | Status |
| :--- | :--- | :--- |
| Validasi produk: nama kosong, stok negatif, harga jual 0 | Ditolak dengan pesan error | LULUS |
| Jual 1 x Rp100.000, modal Rp70.000 | Biaya Rp6.000, laba Rp24.000, stok 5 menjadi 4 | LULUS |
| Jual 3 x Rp50.000, modal Rp30.000 | Biaya Rp8.500, laba Rp51.500, stok 5 menjadi 2 | LULUS |
| Status Dikemas, Dikirim, Selesai | Laporan Desember 2026 Rp75.500, grafik sama dengan laporan | LULUS |
| Produk terlaris | Produk B (3 unit) di atas Produk Uji Soal (1 unit) | LULUS |
| Retur 3 unit | Stok bertambah 3 (1 menjadi 4), laba Rp0, laporan tetap Rp75.500 | LULUS |
| Retur kedua | Tidak tersedia, status Retur final | LULUS |
| Jumlah 0 dan melebihi stok | Ditolak ("Jumlah harus lebih dari 0", "Jumlah melebihi stok tersedia (4)") | LULUS |
| Hapus produk tanpa riwayat | Dialog konfirmasi, berhasil | LULUS |
| Hapus produk berriwayat | Ditolak ("sudah memiliki riwayat pesanan") | LULUS |
| Persistensi tutup/buka aplikasi | Dashboard, Produk, Pesanan, Laporan tetap sama | LULUS |
| Build APK release | `flutter build apk --release` berhasil (`app-release.apk`, 48,7 MB) | LULUS |
| Integration test (`integration_test/`) | `flutter test integration_test -d emulator-5554` pada emulator Medium Phone API 37.0: alur tambah produk, pesanan, status sampai Selesai, laporan, dan retur (1 test) | LULUS |

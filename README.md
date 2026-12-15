# Catatan Penjualan Reseller Online

Aplikasi Flutter (Material 3, offline, SQLite lokal, `provider`) untuk membantu reseller marketplace mengelola data produk & stok, mencatat pesanan marketplace, melacak status pesanan/retur, menghitung laporan laba bersih bulanan, melihat peringkat produk terlaris, serta memantau grafik laba bulanan.

## Identitas Mahasiswa

| Keterangan | Detail |
| :--- | :--- |
| **Nama** | Ni Made Dwi Armitha Sari |
| **NIM** | 2401010045 |
| **Judul Aplikasi** | Catatan Penjualan Reseller Online |
| **Mata Kuliah** | Pemrograman Mobile (SI23P0704) |
| **Kelas** | SI PAGI2 (Kelas B) |
| **Dosen Pengampu** | Ida Bagus Kresna Sudiatmika, S.Kom., M.T. |

## Fitur Wajib & Bonus

1. **Data Produk** — Tambah, lihat, cari berdasarkan nama, ubah, dan hapus produk (nama, harga modal, harga jual, stok) dengan validasi form, dialog konfirmasi hapus, serta proteksi produk yang sudah memiliki riwayat pesanan.
2. **Pencatatan Pesanan Marketplace** — Pilih produk, jumlah unit, dan nama marketplace dengan estimasi biaya platform & laba secara *real-time*, validasi stok atomik di dalam transaksi SQLite, serta penyimpanan *snapshot* harga modal & harga jual.
3. **Status Pesanan** — Alur tervalidasi `Dikemas -> Dikirim -> Selesai` dengan dialog konfirmasi; `Retur` diizinkan dari `Dikemas`, `Dikirim`, atau `Selesai` dan bersifat final (mengembalikan stok tepat satu kali secara atomik dan mengubah laba pesanan menjadi `Rp0`).
4. **Laporan Laba Bersih per Bulan** — Pemilih bulan (`<` / `>`) berdasarkan `tanggal_selesai`, hanya menghitung pesanan berstatus `Selesai` (pesanan `Selesai` yang kemudian diretur otomatis keluar dari laporan bulan penyelesaian).
5. **Produk Terlaris** — Peringkat berdasarkan total unit terjual (`SUM(jumlah)` pesanan `Selesai` pada bulan terpilih, urut menurun dengan nama produk sebagai *tie-break*).
6. **Dashboard Ringkasan** — Menampilkan laba bersih bulan ini, total stok tersedia, dan pesanan aktif (`Dikemas` + `Dikirim`) langsung dari SQLite dengan sinkronisasi otomatis lewat `Provider`.
7. **Bonus: Grafik Laba per Bulan** — Grafik 6 bulan terakhir berbasis agregat laporan yang sama, mendukung nilai positif, nol (`Rp0`), dan negatif (`-Rp...`).

## Aturan Bisnis & Lokasi Konstanta Tarif

Seluruh konstanta tarif dan aturan bisnis murni Dart (tanpa widget) dipusatkan di satu file: **`lib/services/business_rules.dart`**.

- `BusinessRules.platformFeePercent = 5` (5% dari total harga jual)
- `BusinessRules.fixedPlatformFee = 1000` (Rp1.000 per pesanan)
- **Biaya Platform** = `(totalJual * 5 + 50) ~/ 100 + 1000` (dibulatkan ke rupiah terdekat)
- **Laba Bersih** = `totalJual - totalModal - biayaPlatform` (`0` untuk status `Retur`; laba negatif ditampilkan apa adanya)

## Struktur Folder

- `lib/theme/` — `AppTheme` Material 3 terpusat (`#2563EB`, `#F8FAFC`, `#FFFFFF`, `#0F172A`)
- `lib/router/` — Konfigurasi navigasi `go_router` (`AppRouter`, `StatefulShellRoute.indexedStack` 4 tab + rute form & detail `/pesanan/:id`)
- `lib/models/` — Model `Produk` dan `Pesanan` (`toMap` / `fromMap` & `toJson` / `fromJson`)
- `lib/database/` — `DatabaseHelper` (singleton SQLite v1 + `PRAGMA foreign_keys = ON`), `ProdukDao`, `PesananDao`, `ReportDao`
- `lib/services/` — Aturan bisnis murni Dart (`BusinessRules`) & layanan (`ProdukService`, `PesananService`, `ReportService`)
- `lib/providers/` — State management berbasis `provider` (`ChangeNotifier`: `ProdukProvider`, `PesananProvider`, `LaporanProvider`, `DashboardProvider`) terpasang lewat `MultiProvider` di `lib/main.dart`
- `lib/screens/` — `MainNavigationPage`, `DashboardPage`, `ProdukPage`, `ProdukFormPage`, `PesananPage`, `PesananFormPage`, `PesananDetailPage`, `LaporanPage`
- `lib/widgets/` — `EmptyStateView`, `ErrorStateView`, `MonthlyProfitChart`
- `lib/utils/` — `RupiahFormatter`, `DateFormatter`, `ProfitCalculator`
- `test/` — Unit test & widget test menyeluruh (termasuk `test/business_rules_test.dart` & `test/router_test.dart`)
- `integration_test/` — Pengujian integrasi aplikasi penuh pada emulator/perangkat Android

## Cara Menjalankan

### Prasyarat
- Flutter SDK channel stable (teruji pada Flutter `3.41.9` / Dart `3.11.5`)
- Emulator atau perangkat Android

### Menjalankan Aplikasi
```bash
flutter pub get
flutter run
```

### Menjalankan Analisis, Pengujian, & Build APK Release
```bash
dart format lib test integration_test
flutter analyze
flutter test
flutter test integration_test -d emulator-5554
flutter build apk --release
```

File APK release akan dihasilkan di: `build/app/outputs/flutter-apk/app-release.apk`.


## Teknologi

- Flutter (stable) dan Dart 3
- Penyimpanan lokal: `sqflite` (SQLite)
- State management: `provider`
- Navigasi: `go_router`
- Format tanggal dan rupiah: `intl`

## Screenshot

| Dashboard | Produk |
| :---: | :---: |
| ![Dashboard](docs/screenshots/01_dashboard.png) | ![Produk](docs/screenshots/02_produk.png) |

| Pesanan | Laporan |
| :---: | :---: |
| ![Pesanan](docs/screenshots/03_pesanan.png) | ![Laporan](docs/screenshots/04_laporan.png) |

## Contoh Uji dari Soal

| Contoh uji | Hasil |
| :--- | :--- |
| Jual 1 x Rp100.000, modal Rp70.000 | Biaya platform Rp6.000, laba Rp24.000 |
| Jual 3 x Rp50.000, modal Rp30.000 | Biaya platform Rp8.500, laba Rp51.500 |
| Pesanan 3 unit diretur | Stok bertambah 3, laba Rp0 |

Ketiganya diuji otomatis di `test/business_rules_test.dart` dan didemokan langsung di emulator Android.

## Ringkasan Pengujian Aktual

| Cakupan | Perintah | Status |
| :--- | :--- | :--- |
| Format & analisis statis | `dart format lib test integration_test` dan `flutter analyze` | LULUS (`No issues found!`) |
| Unit & widget test | `flutter test` | LULUS (83 test) |
| Pengujian integrasi Android | `flutter test integration_test -d emulator-5554` | LULUS (1 alur penuh) |
| Demo manual di emulator Android (Medium Phone API 37.0) | `flutter run -d emulator-5554` | LULUS (semua fitur wajib dan bonus) |
| Build APK release | `flutter build apk --release` | LULUS (`app-release.apk`) |
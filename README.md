# Gudang LA Grosir

Aplikasi manajemen gudang dan proses serah terima produksi berbasis Flutter, Firebase Authentication, dan Cloud Firestore.

## Fitur Utama

- Manajemen pengguna dengan akun admin, owner, staff, kordinator, custom services, suplayer, dan user.
- Persetujuan serta pengelolaan status pengguna.
- Dashboard ringkasan stok gudang dan sisa proses produksi.
- Manajemen barang, kategori, warna, ukuran, keterangan, dan stok.
- Pencatatan barang masuk dan pengeluaran manual.
- Penyerahan barang dari gudang ke konveksi.
- Penerimaan hasil produksi beserta jumlah jadi, barang rusak, kurang, dan lebih.
- Laporan harian dan bulanan.
- Ekspor laporan ke Excel dan PDF.
- Import serta ekspor data stok Excel.
- Semua jumlah barang menggunakan satuan **pcs**.
- Akses berbasis role melalui Firestore Security Rules.

## Teknologi

- Flutter dan Material UI
- Firebase Authentication
- Cloud Firestore
- Excel, PDF, dan Printing
- Firebase Hosting
- GitHub Actions untuk build dan deployment

## Persyaratan

- Flutter SDK 3.41 atau versi yang kompatibel
- Dart SDK 3.7 atau lebih baru
- Akun Firebase
- Firebase CLI untuk deploy rules dan hosting

## Menjalankan Aplikasi

Pasang dependency:

```bash
flutter pub get
```

Jalankan versi produksi:

```bash
flutter run -t lib/main.dart
```

Jalankan versi development:

```bash
flutter run -t lib/main_dev.dart
```

## Build Web

Versi produksi:

```bash
flutter build web -t lib/main.dart
```

Versi development:

```bash
flutter build web -t lib/main_dev.dart
```

## Firebase

Aplikasi menggunakan dua environment Firebase:

| Environment | Project | Entry point |
|---|---|---|
| Production | `gudang-la` | `lib/main.dart` |
| Development | `gudang-konveksi` | `lib/main_dev.dart` |

Konfigurasi Firebase tersedia di:

- `lib/firebase_options.dart`
- `lib/firebase_options_dev.dart`
- `firebase.json`
- `firestore.rules`

Deploy aturan Firestore secara manual:

```bash
firebase deploy --only firestore:rules --project gudang-la
firebase deploy --only firestore:rules --project gudang-konveksi
```

## Workflow Deployment

GitHub Actions tersedia untuk build dan deployment web:

- `.github/workflows/build_web_release.yml`
- `.github/workflows/build_web_dev.yml`

Workflow melakukan build web serta deployment Hosting dan Firestore Rules.

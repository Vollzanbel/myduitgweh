# Changelog MyDuitGweh

Semua perubahan penting pada aplikasi MyDuitGweh dicatat dalam dokumen ini.

## [1.1.1] - 2026-12-25 (Perbaikan Kritis Data)

### Perbaikan
- **Pulihkan Data**: nominal target, saldo awal, tenggat kosong, dan tautan antar-transaksi kini kembali persis seperti saat dicadangkan. Berkas cadangan lama tetap bisa dipakai karena isinya sejak awal sudah benar.
- **Kategori hilang setelah update**: kategori "Lainnya" dan "Gaji" yang terhapus saat update dari v1.0.1 dipulihkan otomatis beserta transaksinya (schemaVersion 8). Update dari versi lama juga tidak lagi menghapusnya.
- **Koreksi & Reset Saldo**: hasilnya kini sesuai nominal yang diminta walaupun pernah menyetor ke target. Kartu saldo di Beranda tidak lagi ikut menghitung setoran target.
- **Edit setoran target**: memperbarui setoran yang ada beserta potongan di Duit sumbernya, bukan menambah setoran baru. Saat mengedit, setoran target dan transaksi biasa tidak bisa saling diubah jenisnya.
- **Hapus setoran target**: tidak lagi gagal pada setoran kembar dan tidak ikut menghapus transaksi lain yang kebetulan bernominal sama.

---
## [1.1.0] - 2026-12-01 (Redesign UI Neo-Brutalisme)

### Perubahan Antarmuka (UI Art Style Menyeluruh)
- **Sistem Desain Neo-Brutalisme**:
  - Mengubah seluruh tampilan antarmuka aplikasi menjadi gaya visual **Neo-Brutalisme** terinspirasi dari dashboard modern: latar kertas krem berpola dot-grid (`DotGridBackground`), border hitam solid tegas (`1.6–2.0px`), bayangan geser keras (*hard offset shadow* tanpa blur), dan sudut membulat tajam rapi (`8–10px`).
  - Palet warna cerah berkarakter tinggi: Kuning Cerah (`#FACC15`), Hijau Mint (`#34D399`), Biru Elektrik (`#4D96FF`), Ungu Cerah (`#A855F7`), Cyan Segar (`#4CE0D2`), dan Merah Koral (`#FF6B6B`) dengan kontras teks otomatis (`AppColors.contrastText`) agar selalu tajam terbaca.
  - Dukungan penuh **Mode Gelap Neo-Brutalisme** (latar karbon gelap berpola dot-grid dengan kartu gelap berborder tegas dan bayangan hitam pekat).
- **Komponen Inti & Seluruh Layar**:
  - Menambahkan helper dan komponen baru di `lib/core/widgets/neo_brutal.dart` (`NeoBrutal`, `DotGridBackground`, `BrutalSectionHeader`, `BrutalIconBox`, `BrutalProgressBar`).
  - Memperbarui tampilan `AppTheme`, `AppCard`, `PrimaryButton`, `MainScaffold` (navigasi bawah & FAB kotak berborder), `PeriodNavigator`, `TransactionListItem`, `EmptyState`, `ErrorState`, `GlobalErrorView`, `NumericKeypad`, dan `AturSaldoSheet`.
  - Menerapkan art style secara menyeluruh pada Beranda, Riwayat, Statistik, Daftar Duit, Duit Utama, Duit Saldo, Duit Tabungan, Duit Pencapaian, Tambah/Edit Transaksi, Pengaturan, Tentang, Panduan Penggunaan, Splash, Onboarding, dan Layar Kunci PIN.
- **Keamanan Data & Kompatibilitas 100%**:
  - Tidak ada perubahan pada struktur database (`schemaVersion: 7`), format cadangan (`backupVersion: 3`), maupun logika bisnis. Semua data lama pengguna dan berkas cadangan (.json) lama tetap 100% utuh dan kompatibel penuh.

---

## [1.0.2] - 2026-11-09 (Tahap 18)

### Perbaikan Regresi & Peningkatan Kualitas
- **Pemisahan Kategori & Pemulihan Warna Terpusat (Poin 1)**:
  - Mengembalikan isolasi kategori per Duit: membuka form transaksi dari Duit Utama hanya menampilkan kategori Utama; Duit Saldo hanya kategori Saldo; Duit Tabungan hanya kategori Tabungan.
  - Memusatkan tabel konstanta kategori bawaan, palet warna cerah, dan pemetaan ikon ke `lib/core/constants/category_constants.dart`.
  - Mengembalikan tampilan warna-warni pada ikon kategori di seluruh tema (Terang maupun Gelap) tanpa tampilan abu-abu mati.
  - Memberikan warna fallback cerah deterministik dari palet aplikasi untuk kategori kustom buatan pengguna.
  - Migrasi database schemaVersion 7 non-destruktif: memperbaiki label ledger bawaan yang sempat salah tanpa menghapus, mengubah, atau merusak kategori kustom dan transaksi lama pengguna.
- **Pemisahan Alur Duit Pencapaian (Poin 2)**:
  - Memisahkan secara tegas dua tindakan berbeda: **"Buat / Ubah Target"** (nama, nominal target, deadline, ikon, catatan) vs **"Setor ke Target"** (target terpilih, nominal setor, tanggal setor, catatan opsional). Formulir setor TIDAK LAGI meminta nominal target.
  - Tombol "+" di Duit Pencapaian memberikan pilihan dialog jelas antara "Setor ke Target" atau "Buat Target Baru" jika target sudah ada (langsung "Buat Target Baru" jika belum ada target).
  - Tombol "Setor" pada kartu target langsung membuka form setoran dengan target tersebut sudah terpilih otomatis tanpa perlu dropdown.
  - Setor mandiri langsung menambah progres target dan nominal terkumpul secara reaktif tanpa syarat potong duit lain; opsi potong catatan lain tetap berfungsi dengan pemotongan saldo sumber yang sinkron.
- **Komponen Item Riwayat Terpadu & Alur Hapus Transaksi (Poin 3)**:
  - Menstandarkan komponen riwayat transaksi di seluruh aplikasi (`TransactionListItem`) pada Riwayat Utama, Duit Utama, Duit Saldo, Duit Tabungan, Duit Pencapaian, dan Beranda.
  - Menampilkan ikon kategori dengan warna asli, judul kategori/target, catatan, tanggal, format nominal tegas (+ hijau / - merah), tombol tempat sampah, dan gestur geser (swipe-to-delete).
  - Dialog konfirmasi hapus transaksi yang transparan: menjelaskan kategori, nominal, tanggal, serta dampak ke saldo masing-masing Duit.
  - Penghapusan transaksi atomik: menghapus setoran pencapaian otomatis mengurangi progres target; menghapus transaksi transfer/potong antar-duit otomatis menghapus kedua pasangan transaksi dan mengembalikan saldo kedua duit secara bersih di level transaksi database.
- **Pengaman Kualitas & QA (Poin 4)**:
  - Menambahkan rangkaian automated regression tests (`test/tahap_18_regression_safeguards_test.dart`) untuk isolasi kategori, validitas warna, setoran target mandiri & potong duit, penghapusan transaksi atomik, dan konsistensi saldo.
  - Menyusun dokumen panduan pengujian manual 12 langkah cepat sebelum rilis (`docs/QA_CHECKLIST.md`).
  - Memperbarui aturan kerja proyek pada `PROJECT.md`.

---

## [1.0.1] - 2026-11-09 (Tahap 17)

### Fitur & Peningkatan
- **Navigasi Periode Riwayat Transaksi**:
  - Menambahkan bar navigasi periode dengan tombol panah kiri/kanan pada filter Harian, Mingguan, dan Bulanan di Riwayat dan layar tiap Duit.
  - Panah kanan otomatis nonaktif saat berada di periode berjalan (mencegah geser ke masa depan).
  - Ketuk judul periode untuk langsung memilih tanggal/minggu/bulan via date picker.
  - Tombol cepat "Kembali ke Hari Ini / Minggu Ini / Bulan Ini" saat sedang meninjau periode masa lalu.
  - Menambahkan opsi filter **"Semua"** untuk menampilkan seluruh riwayat transaksi tanpa batas waktu dengan sistem paging bertahap (lazy loading) yang ringan.
  - Ringkasan pemasukan, pengeluaran, dan subtotal per tanggal mengikuti periode yang sedang dilihat.
  - Rekomendasi lompat ke periode berisi data saat periode yang dipilih masih kosong.
- **Setor Duit Pencapaian**:
  - Menjamin setoran ke target impian langsung dapat digunakan tanpa mewajibkan mencatat transaksi di duit lain terlebih dahulu.
  - Setoran mandiri langsung menambah saldo impian secara mandiri, sementara opsi potong dompet tetap tersedia sebagai pilihan opsional.
  - Validasi nominal lebih dari Rp 0 dan maksimal 15 digit.
- **Sinkronisasi Versi Terpusat**:
  - Versi aplikasi terpusat pada `AboutText.appVersion` (`1.0.1+2`), tersinkron otomatis pada berkas cadangan dan halaman Pengaturan/Tentang.

### Pemeliharaan & Resiliensi
- Menjaga data lama, kompatibilitas mundur impor backup (v1, v2, v3), dan integritas saldo di seluruh periode waktu.

---

## [1.0.0] - 2026-10-28 (Tahap 16)
- Rilis perdana dengan arsitektur 4 jenis Duit (Utama, Saldo, Tabungan, Pencapaian).
- Penghilangan konsep akun/dompet perbankan yang rumit menjadi satu dompet internal otomatis per Duit.
- Penyimpanan lokal SQLite (Drift) persisten dan cadangan JSON v3.


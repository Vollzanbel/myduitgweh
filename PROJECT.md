# MyDuitGweh - Konteks Proyek

Aplikasi pencatat keuangan pribadi untuk Android yang berjalan secara offline.

---

## TUJUAN
Mencatat pemasukan dan pengeluaran harian, mengelola dompet (Uang Utama, Saldo, Tabungan), serta melihat statistik dengan grafik interaktif.

---

## TECH STACK
- **Framework**: Flutter + Dart
- **State Management**: flutter_riverpod
- **Routing & Navigasi**: go_router
- **Database Lokal**: drift (SQLite)
- **Visualisasi & Grafik**: fl_chart
- **Formatting**: intl (format rupiah & tanggal)
- **Tipografi**: google_fonts (Plus Jakarta Sans)

---

## STRUKTUR FOLDER (Berbasis Fitur)
```text
lib/
  main.dart
  app.dart
  core/
    constants/
    models/
    providers/
    routes/
    services/      (cadangan, salinan otomatis, PIN)
    theme/
    utils/
    widgets/
  data/
    database/
    models/
    repositories/
  features/
    splash/
      presentation/
    onboarding/
      presentation/
    security/
      presentation/
    backup/
      presentation/
    home/
      presentation/
      providers/
    transactions/
      presentation/
      providers/
    wallets/
      presentation/
      providers/
    savings/
      presentation/
      providers/
    statistics/
      presentation/
      providers/
    settings/
      presentation/
      providers/
assets/
  images/
  icons/
  fonts/
  mockups/
test/
  fixtures/        (contoh data dari setiap versi lama)
tool/              (kunci rilis dan pemeriksaan APK)
docs/
```

---

## GAYA VISUAL
Mengusung art style **Neo-Brutalisme / Crisp Paper-Grid Dashboard** yang tegas, rapi, cerah, dan berkarakter:
- **Warna Utama**: Kuning cerah (`#FACC15`) dengan teks kontras hitam pekat (`#141414`)
- **Palet Aksen**: Hijau Mint (`#34D399`), Biru Elektrik (`#4D96FF`), Ungu Cerah (`#A855F7`), Cyan Segar (`#4CE0D2`), dan Merah Koral (`#FF6B6B`)
- **Aksen Tinta Gelap**: Hitam pekat (`#141414`) untuk border solid (`1.6–2.0px`) dan bayangan keras (*hard offset shadow* tanpa blur)
- **Latar Terang**: Kertas krem terang (`#FAF8F2`) berpola *dot-grid* halus
- **Latar Gelap**: Karbon gelap (`#131317`) berpola *dot-grid* halus
- **Kartu**: Putih bersih (`#FFFFFF`) / gelap (`#1D1D24`) dengan sudut tajam rapi (`10px`), border solid, dan hard offset shadow
- **Tombol Utama**: Persegi membulat tegas (`10px`), border solid, hard shadow, teks tebal kontras tinggi
- **Font**: Plus Jakarta Sans (`google_fonts`), judul tebal dengan angka tabular rapi
- **Format Mata Uang**: Selalu format rupiah standar Indonesia: `Rp 1.500.000`
- **Indikator Keuangan**: Pemasukan berwarna hijau tegas, pengeluaran berwarna merah koral
- **Mode Tema**: Mendukung tema terang (Light) dan gelap (Dark) Neo-Brutalisme

---

## ATURAN KERJA
1. Kerjakan **HANYA** yang diminta pada tiap tahap. Jangan menambah fitur lain di luar cakupan permintaan.
2. Seluruh teks antarmuka berbahasa Indonesia.
3. Kode rapi, nama jelas, tanpa kode mati (*dead code*).
4. Setiap tahap selesai: jalankan `flutter analyze` dan perbaiki semua masalah.
5. Di akhir tahap, tulis ringkasan singkat: file yang dibuat/diubah dan cara mencobanya.
6. Jika ada keputusan yang meragukan, pilih opsi paling sederhana dan catat secara transparan.
7. Gunakan istilah duit, bukan dompet atau catatan, pada teks antarmuka.
8. Label di bawah sapaan Beranda memakai format MyDuitGweh (NamaDuit).
9. Sembunyikan saldo (privasi) memakai masking "Rp ••••••" di seluruh aplikasi via MoneyText.
10. Tidak memakai nama merek komersial (gunakan nama generik: Bank, E-Wallet, Tunai) dan sediakan opsi "Lainnya" di setiap pilihan.
11. Dialog tanpa opsi tidak menampilkan dropdown (tampilkan label biasa jika hanya 1 opsi).
12. Alur PIN memiliki 2 pertanyaan pemulihan & konfirmasi hapus data ketik "HAPUS" untuk Reset Total.
13. ATURAN FORMAT CADANGAN (BACKUP): Setiap kali struktur data berubah (menambah, menghapus, atau mengganti kolom), `backupVersion` di `core/constants/backup_constants.dart` wajib dinaikkan (+1) dan `BackupParser` harus tetap bisa membaca berkas dari semua versi sebelumnya. Simpan 1 contoh berkas cadangan dan database per versi di folder `test/fixtures/versi_lama/` untuk uji ketahanan.
14. Label tampilan untuk buku kas pertama adalah "Utama" (Duit Utama / Saldo Duit Utama), menggantikan nama sebelumnya ("Harian"). Kunci internal data tetap 'daily' demi kompatibilitas database dan cadangan.
15. Aplikasi tidak memakai konsep akun yang dipilih pengguna. Setiap duit punya satu dompet internal otomatis. Form tidak boleh bergantung pada prasyarat di layar lain.
16. Setiap migrasi database atau seed baru dilarang menimpa data buatan pengguna (kategori kustom, transaksi, target). Kategori kustom wajib diberi warna fallback dari palet konstan terpusat, bukan abu-abu mati. (schemaVersion: 8, backupVersion: 3).
17. Komponen riwayat transaksi wajib terpadu memakai komponen standar (`TransactionListItem`) dengan ikon kategori berwarna cerah, format nominal jelas (+ hijau / - merah), dan alur hapus atomik dengan dialog konfirmasi dampak saldo.
18. Setiap fitur baru atau perbaikan wajib lulus checklist QA manual (`docs/QA_CHECKLIST.md`) selain lolos uji otomatis `flutter test` dan `flutter analyze`.
19. Setiap akhir tahap yang lulus analyze dan test: naikkan versi jika ada perubahan perilaku, perbarui CHANGELOG, commit, dan push.
20. `applicationId` (`com.myduitgweh.android`) dan kunci rilis tidak boleh diganti. Jika salah satunya berubah, Android menolak pembaruan dan data pengguna harus dipindahkan lagi. APK hanya dibangun dan dirilis lewat GitHub Actions (`docs/PANDUAN_RILIS.md`).

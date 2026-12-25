<div align="center">

<img src="assets/icons/app_icon.png" alt="MyDuitGweh Logo" width="88" />

# MyDuitGweh

**Aplikasi pencatat keuangan pribadi 100% offline untuk Android — ringkas, privat, dan bergaya Neo-Brutalisme.**

<p>
  <a href="https://github.com/vollzanb3l-debug/myduitgweh/releases/latest">
    <img src="https://img.shields.io/github/v/release/vollzanb3l-debug/myduitgweh?style=for-the-badge&label=Versi&color=FACC15&labelColor=141414" alt="Versi Terbaru" />
  </a>
  <img src="https://img.shields.io/badge/Platform-Android-34D399?style=for-the-badge&logo=android&logoColor=141414&labelColor=141414" alt="Android" />
  <img src="https://img.shields.io/badge/Flutter-Dart_3-4D96FF?style=for-the-badge&logo=flutter&logoColor=ffffff&labelColor=141414" alt="Flutter" />
  <img src="https://img.shields.io/badge/Mode-100%25_Offline-A855F7?style=for-the-badge&labelColor=141414" alt="100% Offline" />
</p>

<br />

<p>
  <a href="https://github.com/vollzanb3l-debug/myduitgweh/releases/latest/download/MyDuitGweh-arm64-v8a.apk">
    <img src="https://img.shields.io/badge/Download_APK-Versi_Terbaru-FACC15?style=for-the-badge&logo=android&logoColor=141414&labelColor=141414" height="40" alt="Download APK Langsung" />
  </a>
  &nbsp;
  <a href="https://github.com/vollzanb3l-debug/myduitgweh/releases">
    <img src="https://img.shields.io/badge/Semua_Rilis-Releases-4D96FF?style=for-the-badge&logo=github&logoColor=ffffff&labelColor=141414" height="40" alt="Semua Rilis" />
  </a>
</p>

<p>
  <a href="#fitur-utama">Fitur</a> •
  <a href="#unduh-aplikasi">Unduh APK</a> •
  <a href="#tech-stack">Tech Stack</a> •
  <a href="#menjalankan-secara-lokal">Instalasi Dev</a> •
  <a href="CHANGELOG.md">Changelog</a>
</p>

</div>

---

## Ringkasan

**MyDuitGweh** dirancang sebagai pencatat keuangan harian yang sederhana tanpa konsep dompet perbankan yang rumit. Seluruh data tersimpan langsung di perangkat menggunakan SQLite lokal — tanpa akun, tanpa iklan, dan tanpa koneksi internet.

Mulai **v1.1.0**, antarmuka mengusung gaya visual **Neo-Brutalisme** (pola *dot-grid*, border tegas, warna cerah berkontras tinggi) dengan dukungan penuh **Mode Terang** dan **Mode Gelap**.

---

## Fitur Utama

| Modul | Deskripsi |
| :--- | :--- |
| **4 Kategori Duit** | Pemisahan rapi untuk **Duit Utama**, **Duit Saldo**, **Duit Tabungan**, dan **Duit Pencapaian** (target impian). |
| **Catat Cepat Tanpa Akun** | Tambah pemasukan & pengeluaran langsung dengan nominal, kategori berwarna, tanggal, dan catatan opsional. |
| **Riwayat Lintas Periode** | Navigasi bebas antar periode (**Harian**, **Mingguan**, **Bulanan**, **Semua**), lengkap dengan hapus atomik & penyesuaian saldo otomatis. |
| **Statistik Interaktif** | Grafik tren 7 hari, *Donut Chart* proporsi kategori, *Bar Chart* arus kas masuk vs keluar, dan daftar pengeluaran terbesar. |
| **Privasi & Keamanan** | Kunci aplikasi dengan **PIN 4 digit**, 2 pertanyaan pemulihan terenkripsi, serta fitur **Sembunyikan Saldo (`Rp ••••••`)** per Duit. |
| **Backup & Restore** | Ekspor & impor seluruh data ke berkas `.json`, termasuk dari versi lama, dengan pratinjau saldo sebelum dipulihkan dan salinan otomatis setiap hari. |

---

## Unduh Aplikasi

Pilih versi APK yang sesuai dengan perangkat Android Anda (klik langsung untuk mengunduh file `.apk`):

| Paket APK | Rekomendasi Perangkat | Unduh Langsung |
| :--- | :--- | :--- |
| **`MyDuitGweh-arm64-v8a.apk`** | **Rekomendasi** — mayoritas HP Android modern (64-bit, ukuran paling ringan) | [Download APK](https://github.com/vollzanb3l-debug/myduitgweh/releases/latest/download/MyDuitGweh-arm64-v8a.apk) |
| **`MyDuitGweh-armeabi-v7a.apk`** | HP Android lama (32-bit) | [Download APK](https://github.com/vollzanb3l-debug/myduitgweh/releases/latest/download/MyDuitGweh-armeabi-v7a.apk) |
| **`MyDuitGweh-universal.apk`** | Semua perangkat Android (jika ragu memilih) | [Download APK](https://github.com/vollzanb3l-debug/myduitgweh/releases/latest/download/MyDuitGweh-universal.apk) |

> **Pindah dari v1.1.0 atau yang lebih lama?** Versi `v1.2.0` ke atas terpasang sebagai aplikasi baru di samping yang lama. Jangan copot aplikasi lama sebelum datanya dipindahkan. Langkahnya ada di [`CHANGELOG.md`](CHANGELOG.md).
>
> Berkas cadangan `.json` dari semua versi sebelumnya tetap bisa dipulihkan.

---

## Tech Stack

- **Framework:** Flutter (Dart 3)
- **State Management:** `flutter_riverpod`
- **Database Lokal:** `drift` (SQLite) & `shared_preferences`
- **Keamanan:** `flutter_secure_storage` & `crypto`
- **Routing & Grafik:** `go_router`, `fl_chart`, `google_fonts`, `intl`

---

## Struktur Proyek

```text
lib/
├── main.dart & app.dart        # Entry point, tema, dan konfigurasi router
├── core/                       # Tema Neo-Brutalisme, konstanta, utilitas, service backup/PIN, & widget inti
├── data/                       # Skema Drift SQLite, model data, & repositori
└── features/                   # Layar berbasis fitur (home, transactions, wallets, statistics, backup, settings, security, onboarding)
test/                           # Unit, widget, migrasi backup, & regression tests
tool/                           # Skrip kunci rilis & pemeriksaan APK
docs/                           # Panduan rilis & checklist QA manual
```

---

## Menjalankan Secara Lokal

Pastikan **Flutter SDK (`>= 3.16.0`)** sudah terpasang di perangkat Anda.

```bash
# 1. Clone repositori
git clone https://github.com/vollzanb3l-debug/myduitgweh.git
cd myduitgweh

# 2. Pasang dependensi
flutter pub get

# 3. Jalankan uji otomatis & analisis kode
flutter analyze
flutter test

# 4. Jalankan aplikasi atau build APK ringan per arsitektur
flutter run
flutter build apk --split-per-abi --release
```

Hasil APK release tersedia di `build/app/outputs/flutter-apk/`. Tanpa kunci rilis, hasilnya terpasang sebagai aplikasi terpisah bernama **MyDuitGweh Uji**. Cara merilis ada di [`docs/PANDUAN_RILIS.md`](docs/PANDUAN_RILIS.md).

---

<div align="center">

Dibuat oleh **[Vollzanbel](https://github.com/vollzanb3l-debug)** • Proyek independen 100% offline.

</div>

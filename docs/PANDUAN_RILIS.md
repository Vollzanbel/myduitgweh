# Panduan Merilis MyDuitGweh

Untuk pemilik proyek. Tidak perlu bisa coding.

| Bagian | Kapan dikerjakan |
| :--- | :--- |
| [1. Memasang kunci](#1-memasang-kunci-sekali-saja) | Sekali saja, sebelum rilis pertama |
| [2. Merilis versi baru](#2-merilis-versi-baru) | Setiap ada versi baru |
| [3. Memindahkan data dari aplikasi lama](#3-memindahkan-data-dari-aplikasi-lama-sekali-saja) | Sekali saja, untuk pengguna v1.1.0 atau yang lebih lama |

## Kenapa perlu kunci

Android hanya mau memasang versi baru di atas versi lama kalau tanda tangan keduanya sama. Sampai v1.1.0, GitHub memakai tanda tangan yang berbeda setiap kali membuat APK. Akibatnya pembaruan selalu ditolak, dan aplikasi lama harus dicopot dulu beserta seluruh datanya.

Dengan satu kunci tetap, v1.2.0 dan semua versi sesudahnya bisa langsung dipasang di atas yang lama, dan datanya tetap ada.

---

## 1. Memasang kunci (sekali saja)

1. Buka GitHub di browser komputer ini dan pastikan Anda sudah masuk ke akun pemilik proyek.
2. Buka folder proyek, masuk ke folder `tool`, lalu klik dua kali **`buat_kunci_rilis.cmd`**.
3. Jendela hitam terbuka, kuncinya dibuat, lalu halaman GitHub muncul di browser. Isi seperti ini:
   - **Name**: ketik `KEYSTORE_BASE64`
   - **Secret**: klik kotaknya, lalu tekan **Ctrl+V**. Isinya sudah disalin otomatis.
   - Klik tombol hijau **Add secret**.
4. Kembali ke jendela hitam, tekan **Enter**. Halaman GitHub kedua muncul. Lakukan hal yang sama dengan **Name** `KEYSTORE_PASSWORD`.
5. Kembali ke jendela hitam, tekan **Enter** lagi. Folder **`Kunci Rilis MyDuitGweh`** di Documents terbuka.
6. **Salin folder itu ke tempat lain**, misalnya Google Drive atau flashdisk.

> **Jangan sampai hilang dan jangan dibagikan.** Kunci yang hilang tidak bisa dibuat ulang. Tanpa kunci itu, pembaruan ditolak lagi dan data harus dipindahkan lagi seperti di bagian 3. Jangan taruh folder itu di folder proyek.

---

## 2. Merilis versi baru

Untuk **v1.2.0**, langkah 1 sampai 3 sudah selesai. Begitu kunci terpasang, langsung ke langkah 4.

1. Naikkan versi di `pubspec.yaml`, misalnya dari `1.2.0+6` menjadi `1.2.1+7`. Angka setelah `+` harus selalu naik. Samakan juga `appVersion` di `lib/core/constants/about_text.dart`.
2. Tulis perubahannya di bagian paling atas `CHANGELOG.md`. Bagian itu otomatis menjadi catatan rilis.
3. Kirim ke GitHub (push ke `main`), lalu tunggu **Build Android APK** di tab **Actions** bercentang hijau.
4. Di tab **Actions**, pilih **Release Android APK** di sebelah kiri, klik **Run workflow**, lalu klik tombol hijau **Run workflow**.
5. Setelah bercentang hijau, APK-nya ada di halaman **Releases**.

Di HP, unduh APK yang baru lalu pasang langsung di atas yang lama. Tidak perlu mencopot apa pun.

---

## 3. Memindahkan data dari aplikasi lama (sekali saja)

v1.2.0 terpasang sebagai aplikasi terpisah di samping yang lama, jadi datanya dipindahkan lewat cadangan.

1. **Jangan copot aplikasi lama dulu.**
2. Unduh `MyDuitGweh-arm64-v8a.apk` dari halaman **Releases**, lalu pasang.
3. Buka aplikasi **lama**, masuk ke **Pengaturan**, pilih **Cadangkan Data (Backup)**, lalu ketuk **Lanjut**.
4. Di menu bagikan, pilih **Pulihkan ke MyDuitGweh**. Aplikasi baru terbuka. Kalau yang muncul layar perkenalan, ketuk **Lewati**. Setelah itu isi cadangan ditampilkan beserta saldonya.
5. Cocokkan saldonya dengan aplikasi lama, lalu ketuk **Pulihkan**.
6. Lihat beberapa catatan di aplikasi baru. Kalau semuanya cocok, aplikasi lama boleh dicopot. Simpan berkas cadangannya di luar HP.

Kalau pilihan **Pulihkan ke MyDuitGweh** tidak muncul, kirim berkasnya ke Drive atau ke chat Anda sendiri. Setelah itu buka aplikasi baru, masuk ke **Pengaturan**, pilih **Pulihkan Data**, lalu pilih berkasnya.

> **Jangan memakai "Pulihkan Data" di v1.1.0.** Fitur itu menghilangkan saldo awal walaupun tertulis berhasil. Berkas cadangannya sendiri tidak salah, dan v1.2.0 membacanya dengan benar.

---

## Versi uji

Selama kunci belum dipasang, GitHub hanya membuat aplikasi bernama **MyDuitGweh Uji**. Aplikasi ini terpisah dari yang asli dan tidak bisa diperbarui, jadi pakai hanya untuk mencoba. Unduhnya di tab **Actions**, pilih **Build Android APK** yang terbaru, lalu **`MyDuitGweh-Uji-APKs`** di bagian bawah halaman.

## Kalau ada yang gagal

| Pesan di GitHub | Yang perlu dilakukan |
| :--- | :--- |
| Halaman 404 saat memasang kunci | Masuk dulu ke akun GitHub pemilik proyek, lalu jalankan lagi `buat_kunci_rilis.cmd`. Kunci yang sudah ada dipakai lagi. |
| Kunci rilis belum dipasang | Kerjakan bagian 1. |
| Kunci rilis tidak bisa dibuka | Di **Settings > Secrets and variables > Actions**, hapus `KEYSTORE_BASE64` dan `KEYSTORE_PASSWORD`, lalu jalankan lagi `buat_kunci_rilis.cmd`. |
| Tanda tangan berbeda | Kuncinya bukan kunci yang semula. Kembalikan folder `Kunci Rilis MyDuitGweh` dari salinannya ke Documents, lalu lakukan seperti baris di atas. |
| Versi sudah pernah dirilis | Naikkan versi di `pubspec.yaml` (langkah 1 di bagian 2). |
| Nomor versi turun | Naikkan angka setelah `+` di `pubspec.yaml`. |

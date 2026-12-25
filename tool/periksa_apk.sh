#!/usr/bin/env bash
# Memastikan APK baru bisa dipasang di atas APK lama tanpa menghapus data pengguna.
# Pemakaian: tool/periksa_apk.sh <apk-baru> <apk-lama>
set -euo pipefail

build_tools=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 | sort -V | tail -n 1)

id_and_version() {
  "$build_tools/aapt2" dump badging "$1" |
    sed -n "s/^package: name='\([^']*\)' versionCode='\([^']*\)'.*/\1 \2/p"
}
certificate() {
  "$build_tools/apksigner" verify --print-certs "$1" |
    sed -n 's/^Signer #1 certificate SHA-256 digest: //p'
}

read -r new_id new_version <<< "$(id_and_version "$1")"
read -r old_id old_version <<< "$(id_and_version "$2")"
new_certificate=$(certificate "$1")
old_certificate=$(certificate "$2")
# Tampil di halaman hasil build, jadi bisa dilihat tanpa membuka log
echo "::notice title=APK baru::$new_id versi $new_version, tanda tangan $new_certificate"
echo "::notice title=APK rilis terakhir::$old_id versi $old_version, tanda tangan $old_certificate"

if [ "$new_id" != "$old_id" ]; then
  echo "Keduanya aplikasi yang berbeda, jadi terpasang berdampingan."
elif [ -z "$new_certificate" ] || [ "$new_certificate" != "$old_certificate" ]; then
  echo "::error title=Tanda tangan berbeda::Kunci rilisnya bukan kunci yang dipakai rilis sebelumnya, jadi Android akan menolak pembaruan ini. Pasang lagi kunci yang lama di Secrets."
  exit 1
elif [ "$new_version" -lt "$old_version" ]; then
  echo "::error title=Nomor versi turun::Angka setelah tanda + di pubspec.yaml ($new_version) harus lebih besar dari $old_version."
  exit 1
else
  echo "Bisa dipasang sebagai pembaruan."
fi

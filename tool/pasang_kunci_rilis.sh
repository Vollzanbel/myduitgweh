#!/usr/bin/env bash
# Dijalankan GitHub Actions sebelum membangun APK: menyiapkan kunci tanda tangan
# dari Secrets KEYSTORE_BASE64 dan KEYSTORE_PASSWORD. Lihat docs/PANDUAN_RILIS.md.
# Tanpa kedua Secrets itu tidak ada yang disiapkan, dan hasilnya menjadi versi uji.
set -euo pipefail

if [ -z "${KEYSTORE_BASE64:-}" ] && [ -z "${KEYSTORE_PASSWORD:-}" ]; then
  echo "::warning title=Versi uji::Kunci rilis belum dipasang, jadi APK ini hanya untuk mencoba. Caranya ada di docs/PANDUAN_RILIS.md."
  exit 0
fi

# Spasi atau baris baru bisa ikut tersalin saat Secrets ditempel
KEYSTORE_PASSWORD=$(printf '%s' "${KEYSTORE_PASSWORD:-}" | tr -d '[:space:]')
export KEYSTORE_PASSWORD
key_file=android/kunci-rilis.p12

if ! printf '%s' "${KEYSTORE_BASE64:-}" | tr -d '[:space:]' | base64 --decode > "$key_file" ||
  ! entries=$(keytool -list -storetype PKCS12 -keystore "$key_file" -storepass:env KEYSTORE_PASSWORD); then
  rm -f "$key_file"
  echo "::error title=Kunci rilis tidak bisa dibuka::Isi Secrets KEYSTORE_BASE64 atau KEYSTORE_PASSWORD salah. Pasang ulang keduanya sesuai docs/PANDUAN_RILIS.md."
  exit 1
fi

cat > android/key.properties <<EOF
storeFile=kunci-rilis.p12
password=$KEYSTORE_PASSWORD
keyAlias=$(printf '%s\n' "$entries" | grep PrivateKeyEntry | head -n 1 | cut -d, -f1)
EOF
echo "Kunci rilis siap dipakai."

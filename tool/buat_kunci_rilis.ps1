# Membuat kunci tanda tangan aplikasi, cukup SEKALI untuk selamanya, lalu memandu
# memasangnya di GitHub. Jalankan dengan klik dua kali buat_kunci_rilis.cmd.
# Penjelasannya ada di docs/PANDUAN_RILIS.md.
param(
    # Di luar folder proyek, supaya tidak pernah ikut terkirim ke GitHub
    [string]$Folder = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Kunci Rilis MyDuitGweh'),
    # Hanya membuat kunci tanpa membuka GitHub, untuk menguji skrip ini
    [switch]$TanpaGitHub
)
$ErrorActionPreference = 'Stop'

function New-ReleaseKey {
    $random = New-Object byte[] 24
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($random)
    $password = [BitConverter]::ToString($random).Replace('-', '')

    $request = New-Object Security.Cryptography.X509Certificates.CertificateRequest(
        'CN=MyDuitGweh',
        (New-Object Security.Cryptography.RSACng 2048),
        [Security.Cryptography.HashAlgorithmName]::SHA256,
        [Security.Cryptography.RSASignaturePadding]::Pkcs1)
    $now = [DateTimeOffset]::UtcNow
    $certificate = $request.CreateSelfSigned($now.AddDays(-1), $now.AddYears(50))
    $certificate.FriendlyName = 'myduitgweh'
    $key = $certificate.Export('Pfx', $password)

    New-Item -ItemType Directory -Force $Folder | Out-Null
    [IO.File]::WriteAllText((Join-Path $Folder 'KEYSTORE_PASSWORD.txt'), $password)
    [IO.File]::WriteAllText((Join-Path $Folder 'KEYSTORE_BASE64.txt'), [Convert]::ToBase64String($key))
    [IO.File]::WriteAllText((Join-Path $Folder 'BACA SAYA.txt'), @'
JANGAN HAPUS FOLDER INI DAN JANGAN DIBAGIKAN KE SIAPA PUN.

Isinya kunci tanda tangan aplikasi MyDuitGweh. Tanpa kunci ini, versi baru tidak
bisa dipasang di atas versi lama dan data di HP harus dipindahkan lagi.

Simpan salinan folder ini di tempat lain, misalnya Google Drive atau flashdisk.
'@)
    # Ditulis paling akhir: selama berkas ini ada, kunci tidak dibuat ulang
    [IO.File]::WriteAllBytes((Join-Path $Folder 'kunci-rilis.p12'), $key)
}

if (Test-Path (Join-Path $Folder 'kunci-rilis.p12')) {
    Write-Host 'Kunci sudah pernah dibuat, jadi yang itu dipakai lagi. Tidak ada yang diganti.'
} else {
    New-ReleaseKey
    Write-Host 'Kunci baru selesai dibuat.' -ForegroundColor Green
}
Write-Host "Tersimpan di: $Folder"
if ($TanpaGitHub) { return }

$repository = (git -C $PSScriptRoot remote get-url origin) -replace '\.git$', ''
foreach ($name in 'KEYSTORE_BASE64', 'KEYSTORE_PASSWORD') {
    Set-Clipboard ([IO.File]::ReadAllText((Join-Path $Folder "$name.txt")))
    Start-Process "$repository/settings/secrets/actions/new"
    Write-Host ''
    Write-Host 'Halaman GitHub terbuka di browser. Isi seperti ini:' -ForegroundColor Yellow
    Write-Host "  1. Kotak Name   : ketik $name"
    Write-Host '  2. Kotak Secret : klik kotaknya, lalu tekan Ctrl+V'
    Write-Host '  3. Klik tombol hijau "Add secret"'
    Read-Host 'Kalau sudah, kembali ke jendela ini lalu tekan Enter' | Out-Null
}
Set-Clipboard ' '

Write-Host ''
Write-Host 'Selesai. Salin folder kunci tadi ke Google Drive atau flashdisk, karena' -ForegroundColor Green
Write-Host 'kunci yang hilang tidak bisa dibuat ulang.' -ForegroundColor Green
Start-Process $Folder

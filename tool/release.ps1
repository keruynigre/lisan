# Yeni sürüm yayınlar: pubspec.yaml'daki sürümle APK üretir ve GitHub Releases'a yükler.
# Telefondaki uygulama bir sonraki açılışta (veya Profil > Güncellemeleri denetle ile) bunu bulur.
#
# Kullanım:  .\tool\release.ps1 -Notes "Yeni üniteler eklendi"
# Önce pubspec.yaml'daki "version:" satırını artır (ör. 1.3.0+4 -> 1.4.0+5).
param([string]$Notes = "Hata düzeltmeleri ve iyileştirmeler")
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

$line = Select-String -Path pubspec.yaml -Pattern '^version:\s*(\S+)' | Select-Object -First 1
$full = $line.Matches[0].Groups[1].Value
$ver = $full.Split('+')[0]
$tag = "v$ver"
cmd /c "gh release view $tag >nul 2>&1"
if ($LASTEXITCODE -eq 0) { throw "$tag zaten yayınlanmış. Önce pubspec.yaml'daki sürümü artır." }

flutter test
if ($LASTEXITCODE -ne 0) { throw 'Testler başarısız, yayınlanmadı.' }
flutter build apk --release --split-per-abi
if ($LASTEXITCODE -ne 0) { throw 'Derleme başarısız.' }

$out = 'build\app\outputs\flutter-apk'
$files = @()
foreach ($abi in 'arm64-v8a', 'armeabi-v7a') {
  $dst = "$out\lisan-$ver-$abi.apk"
  Copy-Item "$out\app-$abi-release.apk" $dst -Force
  $files += $dst
}
gh release create $tag @files --title "Lisan $ver" --notes $Notes
Write-Host "Yayınlandı: $tag" -ForegroundColor Green

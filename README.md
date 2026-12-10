# Lisan

Türkçe konuşanlar için İngilizce öğrenme uygulaması (Flutter, Android). Kişisel kullanım içindir.

## Özellikler
- 20 ünite, her ünitede 5 ders ve ünite sonu sınavı
- Gramer notları, kelime kartları (aralıklı tekrar), telaffuz puanı
- Avatar Emma ile senaryolu konuşmalar (internetsiz) ve serbest sohbet
  (Claude API ya da kendi modelin: Ollama, llama.cpp, LM Studio, vLLM; Unsloth ile eğitilmiş GGUF modeller dahil)
- Günlük hatırlatma, rozetler, seri dondurma
- Uzaktan güncelleme: uygulama GitHub Releases'daki yeni sürümü bulup kurar

## Yeni sürüm yayınlama
1. `pubspec.yaml` içindeki `version:` satırını artır (ör. `1.3.0+4` → `1.4.0+5`).
2. Çalıştır:
   ```powershell
   .\tool\release.ps1 -Notes "Neler değişti"
   ```
   Betik testleri çalıştırır, APK'ları derler ve `gh` ile GitHub Releases'a yükler.
3. Telefondaki uygulama açılışta (günde bir kez) veya Profil → *Güncellemeleri denetle* ile yeni sürümü indirir.

Not: Güncellemenin üstüne kurulabilmesi için APK'lar hep aynı anahtarla imzalanmalı.
Şu an release derlemeleri bu bilgisayardaki debug anahtarıyla (`~/.android/debug.keystore`) imzalanıyor;
başka bir bilgisayardan yayınlarsan o dosyayı da taşı.

## Geliştirme
```powershell
flutter pub get
flutter test
flutter build apk --release --split-per-abi
```

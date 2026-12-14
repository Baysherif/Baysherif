# Şınav Koçu – Kurulum

## En kolay yol: APK'yı GitHub derlesin (bilgisayara bir şey kurmadan)

1. https://github.com adresinde ücretsiz hesap aç.
2. Sağ üstteki **+** → **New repository**. Bir ad ver (örn. `sinav-kocu`) ve
   **Create repository** de.
3. Açılan sayfada **uploading an existing file** bağlantısına tıkla. Zip'ten
   çıkardığın `sinav_kocu` klasörünün **içindekilerin hepsini** sürükleyip bırak:
   `.github`, `lib`, `test`, `pubspec.yaml`, `KURULUM.md`. `.github` klasörü
   mutlaka gelmeli. Sonra **Commit changes** de.
4. Üstteki **Actions** sekmesine geç. "APK oluştur" işi kendiliğinden başlar ve
   yaklaşık 5–10 dakika sürer. Yeşil ✓ görünce işe tıkla.
5. Sayfanın altındaki **Artifacts** bölümünden `sinav-kocu-apk` dosyasını indir.
   İçinden `app-release.apk` çıkar.
6. APK'yı telefona at (kabloyla, WhatsApp'la kendine ya da Drive'la). Telefonda
   aç ve "bilinmeyen kaynaklardan yükleme" iznini ver.

Kırmızı ✗ çıkarsa işe tıkla, hatalı adımın metnini kopyala ve Claude'a gönder.

## Kendi bilgisayarında derlemek istersen

Kamera vücudunu yandan izler. Dirsek açısına ve kalçanın omuz–topuk çizgisine
göre tekrarları **Doğru** ya da **Hatalı** olarak sayar ve sesli uyarı verir:
"Daha aşağı in", "Kalçanı kaldır", "Kalçan çok yukarıda".

### Android (Windows bilgisayarla)

1. **Flutter'ı kur:** https://docs.flutter.dev/get-started/install/windows/mobile
   sayfasındaki adımları izle. Android Studio da kurulacak. Sonra komut satırında
   `flutter doctor` çalıştır ve Android satırlarında ✓ gör.
2. **Projeyi oluştur:**
   ```
   flutter create --org com.sinavkocu sinav_kocu
   ```
3. Bu paketteki `lib/`, `test/` klasörlerini ve `pubspec.yaml` dosyasını yeni
   `sinav_kocu` klasörüne kopyala. Sorulursa üzerine yaz.
4. **Kamera izni:** `android/app/src/main/AndroidManifest.xml` dosyasında
   `<application` satırının hemen üstüne şunu ekle:
   ```xml
   <uses-permission android:name="android.permission.CAMERA"/>
   ```
5. **minSdk:** `android/app/build.gradle` (ya da `build.gradle.kts`) içinde
   `minSdk = flutter.minSdkVersion` satırını `minSdk = 21` yap. Değer zaten
   21 veya üstüyse dokunma.
6. Klasörde şunları çalıştır:
   ```
   flutter pub get
   flutter test
   ```
7. **Telefona kur:**
   - **USB ile:** Telefonda Ayarlar → Telefon hakkında → "Yapım numarası"na 7 kez
     dokun. Geliştirici seçenekleri → USB hata ayıklama'yı aç. Telefonu bağla ve
     `flutter run --release` çalıştır.
   - **APK dosyasıyla:** `flutter build apk --release` çalıştır. Oluşan
     `build/app/outputs/flutter-apk/app-release.apk` dosyasını telefona at, aç ve
     "bilinmeyen kaynaklardan yükleme" iznini ver.

Bundan sonra uygulama telefonunda normal bir uygulama gibi simgesiyle durur.

`flutter pub get` sürüm hatası verirse `flutter pub upgrade --major-versions`
komutunu dene. `camera` paketini 0.11'e yükseltme, çünkü kamera görüntü biçimi
değişiyor.

## iPhone

Aynı kod iPhone'da da çalışır, ama derlemek için **Mac ve Xcode** gerekir.
Apple, Windows'tan derlemeye izin vermiyor. Mac'in yoksa Codemagic gibi bir bulut
derleme servisi kullanabilirsin. Bunun için Apple Developer hesabı da gerekir
(yıllık ücretli).

Mac'te iki ayar yapman gerekir:
- `ios/Runner/Info.plist` dosyasına şunu ekle:
  ```xml
  <key>NSCameraUsageDescription</key>
  <string>Şınav formunu algılamak için kamera kullanılır.</string>
  ```
- `ios/Podfile` dosyasında en üste `platform :ios, '15.5'` yaz.

Sonra `flutter run --release` çalıştır.

## Kullanım

- Telefonu **yan tarafına**, 1,5–2 m uzağa, yere yakın ve **yatay** koy. Ön
  kamera sana baksın.
- Başından ayağına kadar **tüm vücudun** kadrajda olsun. Ortam aydınlık olsun.
- Kollar düz, vücut dümdüz plank pozisyonu al. "Hazır! Başla" sesini duyunca
  çekmeye başla.
- Doğru tekrarda sayıyı söyler. Hatalı tekrarda hatanın adını söyler.

## Ayar

Eşikler `lib/pose_logic.dart` içinde, `RepCounter` sınıfının başında:
- `downAngle = 95`: Dirsek bu açının altına inmeli. Daha derin istiyorsan 85 yap.
- `sagLimit = 0.10` / `pikeLimit = 0.12`: Bel çökmesi ve kalça yüksekliği
  toleransı. Küçük sayı daha katı demek.

Kamera yandan baktığı için dirseklerin yana açılmasını göremez. Bunu kendin kontrol
et: dirsekler gövdeye yaklaşık 45° açıyla durmalı.

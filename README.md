# Oche Darts 3D · İlk native iOS sürümü

SwiftUI, SceneKit ve iOS 16+. Proje herhangi bir web sunucusu olmadan bilgisayara karşı oynanabilecek şekilde hazırlandı. Bu kaynak paketinin ilk Xcode derlemesi henüz doğrulanmadı.

## Mac olmadan ilk kontrol

1. ZIP'i aç. İçindekileri ayrı bir özel Git deposunun köküne ekle. GitHub'da tarayıcıdan yükleme sınırına takılırsan GitHub Desktop ile dosyaları depoya kopyalayıp commit ve push yap. codemagic.yaml ve OcheDarts.xcodeproj aynı seviyede olmalı. Eski web projesini koru.
2. Codemagic içinde Add application ile depoyu bağla. YAML yapılandırmasını seç. Start new build üzerinden ilgili dalı ve **ios-check** akışını başlat. Bu akış Apple hesabı, sertifika veya API anahtarı kullanmaz. TestFlight'a yükleme yapmaz.
3. Derleme günlüğünde Swift kural testlerini kontrol et. Artifacts içindeki Home.png ve Match.png dosyalarını aç. Logo, tahta, yarı saydam el, ok ve iki skor görünmeli. Simülatör kontrolü uygulamanın çalışmaya devam ettiğini sınar. Görsel hizalamayı elle kontrol et.
4. Bir hata çıkarsa ilk error satırını ve çevresindeki günlük satırlarını incele. Anahtar ve sertifikaları paylaşma.

## TestFlight kurulumu

1. Apple Developer hesabında App ID ve App Store Connect uygulama kaydını oluştur. Örnek kimlik com.ochedarts.game3d. Başka bir kimlik kullanıyorsan project.pbxproj, OcheDarts.entitlements ve codemagic.yaml içindeki tüm örnekleri birlikte değiştir. Mevcut bir uygulamayı güncellemek istiyorsan onun kimliğini ve uygun sürüm numarasını kullan. Bu sürüm web kayıtlarını aktarmıyor.
2. Sign in with Apple ve iCloud (CloudKit) yeteneklerini etkinleştir. iCloud.com.ochedarts.game3d kapsayıcısını App ID'ye bağla. CloudKit Console geliştirme ortamında OchePlayer kayıt tipini ve progress alanını Bytes türünde tanımla. TestFlight için şemayı Production ortamına dağıt. Uygulama özel veritabanını kullanır.
3. Codemagic takım ayarlarında Apple Developer Portal entegrasyonuna App Store Connect API anahtarını OcheApple adıyla ekle veya YAML içindeki adı mevcut entegrasyona göre değiştir. Apple Distribution sertifikasını özel anahtarıyla ve yetenekleri içeren App Store profilini Codemagic imzalama ayarlarına ekle. Gizli bilgileri Git'e koyma.
4. PROJECT_BUILD_NUMBER değerinin önceki yüklemelerden yüksek olmasını sağla. **ios-testflight** akışını elle başlat. Başarılı olursa IPA App Store Connect'e yüklenir. Harici beta incelemesi ve mağaza incelemesi otomatik başlatılmaz. İşleme tamamlanınca TestFlight iç test grubuna derlemeyi ekle.
5. Gerçek cihazda 301, 501, Cricket, atış hissi, titreşim ve dart seçimini dene. Önce misafir olarak bir dart kaydet. Hesabım üzerinden Apple ile giriş yapıp Şimdi yedekle'yi seç. Adı değiştirip Buluttan geri yükle ve Önceki kayda dön seçeneklerini dene. Yedeği silme işlemi cihaz kaydını korur. İkinci cihazda aynı Apple ve iCloud hesabını kullan.

## Kapsam

Misafir ilerlemesi uygulamanın yerel dosyasında saklanır. Apple oturumu uygulama süreci boyunca tutulur. Giriş, mevcut cihaz kaydını otomatik olarak buluta yazmaz. Aynı cihazdaki misafir kaydı ortaktır. Yedekleme oyuncu adı, istatistikler ve koleksiyonu kapsar. Devam eden maç yedeklenmez.

Online maçlar, web hesabı aktarımı, kişisel kalibrasyon, başarımlar, sesler ve tur sonu çapraz kamera henüz taşınmadı. Mağaza gönderiminden önce cihaz testlerini, görsel kullanım haklarını ve Apple gizlilik beyanlarını tamamla.

[Codemagic iOS rehberi](https://docs.codemagic.io/yaml-quick-start/building-a-native-ios-app/)

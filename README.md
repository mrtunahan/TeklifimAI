<p align="center"><img src="App/Assets.xcassets/AppIcon.appiconset/Icon.png" width="96" alt="Teklifim AI"></p>

# Teklifim AI

Türkçe konuşarak veya yazarak fiyat teklifi hazırlayan iPhone uygulaması. İş kalemlerini gözden geçir, miktarı ve birim fiyatı düzelt, PDF’i iOS paylaşım menüsünden gönder. Hesap açmak veya API anahtarı eklemek gerekmez.

## İlk deneme

1. Xcode 16 veya daha yeni bir sürümde **TeklifimAI.xcodeproj** dosyasını aç.
2. **TeklifimAI** şemasını ve iOS 17 veya üzeri bir iPhone simülatörünü seç. **Run** ile başlat.
3. **Elektrik → Metinle gir → Örneği kullan → Düzenle** yolunu izle. Üç kalemin toplamı **4.650,00 TL** olmalı.
4. **KDV ekle → %20** seç. Toplam **5.580,00 TL** olur. **Kaydet ve PDF’i gör** ile paylaşım ekranına geç.

Fiziksel cihazda denemek için **Signing & Capabilities → Team** alanından geliştirici hesabını seç. Gerekiyorsa benzersiz bir Bundle Identifier kullan. Türkçe ses tanımayı gerçek bir iPhone’da dene.

## Müşteri ve teklif takibi

1. Ana ekrandan **Müşteriler ve teklifler** bölümünü aç. **Müşteriler** sekmesinde bir ada dokunarak o müşterinin geçmişini en yeni tarihten başlayarak görebilirsin. **Teklifler** sekmesi tüm arşivi gösterir.
2. Bir teklifin durum etiketine dokun ve **Beklemede**, **Onaylandı** veya **Reddedildi** seç. Bu değişiklik doğrudan kaydedilir. Teklif düzenleme ekranındaki durum seçimi ise **Kaydet** ile uygulanır. Durum bilgisi PDF’e yazılmaz.
3. Duruma göre filtrele veya müşteri adı, hizmet, iş alanı ya da teklif numarasıyla ara. Müşteri geçmişindeyken **+** düğmesiyle aynı müşteriye yeni bir teklif başlatabilirsin. Düzenleme ekranındaki kişi simgesi de kayıtlı isimleri getirir.

Gruplama müşteri adına göre yapılır. Türkçedeki büyük ve küçük harf farkları ile fazladan boşluklar yok sayılır. Adaşları ayırmak için ada işletme veya şube gibi ayırt edici bir bilgi ekle. Adsız kayıtlar **Müşteri belirtilmedi** grubunda yer alır. Yeni teklifler, kopyalar ve durum bilgisi olmayan eski kayıtlar **Beklemede** olarak başlar. Teklifler bu cihazda saklanır.

## Kapora ve tahsilatlar

1. Teklifi **Onaylandı** olarak işaretle. Ana ekrandan **Tahsilatlar** bölümünü veya teklif satırındaki **Tahsilatlar** düğmesini aç.
2. **Ödeme ekle** ile **Kapora** ya da **Kısmi ödeme** seç. Tutarı, ödeme tarihini ve istersen bir not gir. **Kalanı doldur** bakiyenin tamamını girer. Kaydetmeden önce ödeme sonrası kalanı görebilirsin.
3. Geçmişteki kayda dokunarak tutarı, türü, tarihi veya notu düzelt. Silme işlemi onay ister. Kalan tutar sıfır olduğunda teklif tamamlanan tahsilatlar arasında görünür.

Özet, tüm dönemlerdeki onaylı teklifleri kapsar. Kalan tutar, indirim ve KDV sonrasındaki teklif toplamından kapora ve diğer ödemelerin çıkarılmasıyla bulunur. Aylık teklif raporunun toplamı ödemelerle değişmez. Ödeme bilgileri müşteriye giden PDF’e eklenmez. Uygulama para çekmez veya göndermez.

Sıfır, negatif, ileri tarihli veya bakiyeyi aşan ödeme kaydedilemez. Tahsilat içeren bir teklifin toplamı tahsil edilenin altına düşürülemez. Teklifi silmek ya da onay durumunu değiştirmek için önce ödeme kayıtlarını kontrol edip kaldırmak gerekir. Kopyalara ödeme aktarılmaz. Mevcut teklifler, ödeme kayıtları yoksa sıfır tahsilatla açılır.

## Ödeme vadeleri ve bildirimler

1. **Tahsilatlar** bölümünden kalan bakiyesi olan onaylı bir teklif seç. **Vade belirle** ile kalan tutarın tamamı için bir tarih kaydet. Vade, teklifin geçerlilik süresinden bağımsızdır ve müşteri PDF’ine eklenmez.
2. **Geciken**, **Bugün** veya **Yaklaşan** kartına dokunarak ilgili teklifleri gör. Kartlar aramaya uyan açık alacakların sayısını ve kalan tutarını gösterir. Yaklaşan dönem yarından başlayarak 7 günü kapsar. Daha uzak tarihler de açık listesinde görünür.
3. İstersen **Bildirim al** seçeneğini aç, yerel saati seç ve iOS bildirimlerine izin ver. **Bildirimi dene** üç saniye sonrasına örnek bir bildirim kurar. İzin verilmezse vade takibi çalışmaya devam eder. İzni sonradan teklifin tahsilat ekranından açabilirsin.
4. Seçilen saatte vadeden bir gün önce, vade günü ve ertesi gün için yalnızca gelecekteki bildirimler planlanır. Geçmiş bir vade girildiğinde tüm saatler geçtiyse sıradaki uygun saatte bir kere hatırlatılır. Bildirimde teklif numarası görünür. Müşteri adı ve tutar uygulamada kalır.

Kısmi ödeme sonrasında vade kalan tutar için geçerli olur. Tam tahsilatta hatırlatmalar durur. Bir ödeme düzeltilip bakiye tekrar açılırsa kayıtlı vade ve ilerideki saatler tekrar kullanılır. **Vadeyi kaldır** bildirimleri de kaldırır. Onay geri alındığında veya teklif silindiğinde hatırlatmalar iptal edilir. Yeni teklif kopyalarına vade aktarılmaz.

iPhone bildirimleri cihazda planlar. Uygulamanın açık olması gerekmez. iOS bildirim sınırına yer bırakmak için en yakın 60 hatırlatma sıraya alınır. Uygulama açıldığında, gün değişiminde ve arşiv güncellemelerinde sıra yenilenir. Odak modu ve iOS bildirim ayarları gösterimi etkileyebilir.

## Aylık raporlar

- Ana ekrandan **Raporlar** bölümüne gir. Ay adından veya oklardan bir dönem seç. Alttaki altı aylık grafikte bir sütuna dokunarak o aya geçebilirsin.
- Tüm tutarlar, teklifin indirim ve KDV seçimi uygulandıktan sonraki toplamına dayanır. Aylık tutar üç durumun toplamıdır. Tahsilat veya ciro anlamına gelmez.
- **Onay oranı** o ay onaylı görünen teklif sayısının ayın tüm tekliflerine oranıdır. Örneğin 3 onaylanan, 2 bekleyen ve 1 reddedilen teklifte oran %50 olur. Teklif yoksa oran gösterilmez.
- Durum satırından ilgili teklifleri aç. Bir teklifin durumunu sonradan değiştirirsen güncel durum teklifin düzenlendiği aya yansır. Gruplama cihazın yerel saat dilimine göre yapılır. Silinen teklifler rapordan çıkar.

## PDF tasarımı ve imza

- **İşletmem → Logo ve PDF şablonu** üzerinden Modern, Kurumsal veya Klasik tasarım seç. Fotoğraflar’dan bir logo ekleyebilirsin. Bu seçimler yeni tekliflerde kullanılır.
- Düzenleme ve PDF önizlemesi ekranlarında **Şablon, logo ve imza** bölümünden yalnızca o teklife ait tasarımı değiştir. Görsel seçebilir veya parmağınla imza çizebilirsin. Uyguladıktan sonra son halini kontrol edip PDF’i paylaş.
- İmza görseldir. Sertifikalı elektronik imza işlevi yoktur. Yeni müşteriye teklif kopyalarken imza temizlenir. Kayıtlı bir teklifi düzenlerken imzayı kontrol et.
- Tasarım ve görseller cihazda dosya korumasıyla saklanır. Eski tekliflerin kayıtlı tasarımı varsayılan logo değiştiğinde korunur. Tasarım alanı bulunmayan eski arşivler Modern şablonla açılır.
- A4 çıktı her sayfada müşteri, tarih, numara ve sütunları tekrarlar. İndirim, vergi, toplam, koşullar ve varsa imza son sayfadadır.

## İş alanları

| İş alanı | Hazır hizmetlerden örnekler |
| --- | --- |
| Elektrik | Priz değişimi, kablo, pano kurulumu |
| Su tesisatı | Musluk değişimi, boru döşeme, kaçak tespiti |
| Klima | Montaj, bakım, ek bakır boru |
| Boya ve badana | İç cephe, astar, alçı tamiri |
| Seramik ve fayans | Fayans döşeme, derz dolgu, süpürgelik |
| Marangozluk | Dolap montajı, kapak değişimi, mutfak tezgâhı |
| Temizlik | Saatlik ev temizliği, cam temizliği, koltuk yıkama |

Yedi alanda 16’şar hazır hizmet ve 76 alternatif ifade var. Fiyatlarım ekranında terimleri ve diğer söylenişlerini arayabilirsin. Her alanda ayrıca işçilik ve serbest kalem eklenebilir. Örneklerdeki tutarlar deneme verisidir. Şablonlar varsa kayıtlı birim fiyatla açılır.

## Fiyatlarım

1. Ana ekranda iş alanını seç ve **Fiyatlarım** bölümünü aç. Hazır bir hizmete dokun veya **Yeni fiyat ekle** ile ad, birim ve fiyat gir.
2. Elektrik için Priz değişimi 350 TL/adet, Sigorta değişimi 450 TL/adet ve Kablo 80 TL/m kaydet. “Dört priz, iki sigorta, otuz metre kablo” dediğinde KDV öncesi toplam 4.700 TL olmalı.
3. Birim fiyatı teklif satırından da ekleyebilir veya güncelleyebilirsin. **Kaydet** ile onayladığın fiyatlar yeni teklifler için kullanılır. Mevcut teklifler değişmez.

Eşleşmede iş alanı, hizmet adı ve birim dikkate alınır. Elektrikte priz ve sigorta, tesisatta musluk için “değişimi” sözcüğü atlanabilir. Benzer görünen başka hizmetlere otomatik fiyat atanmaz. Açıkça söylediğin fiyat önceliklidir. Kayıtlar bu cihazda tutulur.

## Ses ve metin girişi

> Ahmet Bey’e 3 tane priz değişimi tanesi 350 lira, 20 metre kablo metresi 80 lira, işçilik 2.000 lira. Yüzde 20 KDV ekle. Teklif 15 gün geçerli.

Miktarı, birimi, hizmeti ve **birim fiyatı** sırayla söyle. Kalemleri “lira”, “TL”, virgül veya satır sonuyla ayır. Tek bir hizmet için “işçilik 2.000 lira” yeterli. “3 adet priz tanesi 900 lira” 2.700 TL, “3 adet priz toplam 900 lira” 900 TL eder. “3 adet priz 900 lira” için birim fiyat veya kalem toplamı seçmeden kaydedemezsin. Toplu fiyat, miktar değişse bile sabit kalır. Kuruşuna kadar bölünmeyen tutarlar PDF’te toplu fiyat olarak gösterilir.

“12 bin BTU klima montajı” ve “25 amper sigorta” gibi teknik değerler hizmet adında kalır. “R32”, “18 mm MDF”, “20’lik PPRC” ve “60’a 60” gibi ifadelerde sayılar ürünün özelliğidir. Farklı teknik özelliklerde fiyat eşleşmesi yapılmaz.

### Günlük konuşmayla teklif

Ana ekrandaki konuşma örneği seçili mesleğe göre değişir. Kayıt sırasında mikrofonu durdurduğunda kalemler düzenlenebilir biçimde gösterilir.

| İş alanı | Örnek ifade |
| --- | --- |
| Elektrik | Ayşe Hanım için iki kaçak akım rölesi takacağız. Tanesi bin beş yüz lira. |
| Su tesisatı | Sekiz metre PPRC boru döşeyeceğiz, metresi yüz elli lira. Bir de iki dirsek, tanesi elli lira. |
| Klima | İki kilo R32 gaz dolumu kilosu bin lira. |
| Boya ve badana | Seksen metrekare saten alçı yapacağız, metrekaresi yüz lira. Yüzde on indirim yap. |
| Seramik ve fayans | Yirmi metrekare altmışa altmış kalebodur döşeyeceğiz, metrekaresi beş yüz lira. |
| Marangozluk | Dört frenli menteşe takacağız, tanesi iki yüz lira. İşçilik de bin lira olsun. |
| Temizlik | Beş değil altı saat ev temizliği, saati dört yüz lira. |

- “Yanlış söyledim, üç değil beş tane” son kalemin miktarı ve birimi uyuyorsa uygulanır. Belirsiz düzeltmeler kontrol için gösterilir.
- “İşçilik hariç” ve “malzeme dahil” ifadeleri teklif notuna girer. Bunlar mevcut satırları silmez. “Teklif bir hafta geçerli olsun” süreyi 7 gün yapar.
- “Yüzde on indirim yap” veya “toplamdan beş yüz lira düş” komutuyla teklifin tamamına bir indirim uygulanır. İndirim, satırların toplamından düşülür. KDV bundan sonra eklenir veya dahil tutardan ayrılır. Birden çok indirim ve satır bazlı pazarlık için tutarları elle kontrol et.
- “KDV dahil olsun” gibi oransız bir komutta oranı seçmeden veya KDV ayarını değiştirmeden PDF oluşturamazsın. Eski teklifler kendi tutarlarını korur.

**Kaynak metin** bölümünden sonucu karşılaştır. Çözümlenemeyen ifadeler varsa gözden geçirmeden kaydetme düğmesi etkinleşmez. Yanlış algılanan bir sayı yine de geçerli görünebilir. Paylaşmadan önce tutarları kontrol et.

- Miktar ve fiyat en çok iki ondalık basamak içerir. Türkçe yazımda “1.250,50” kabul edilir. Tutarlar satır başına kuruşa yuvarlanır.
- Teklif genelinde KDV belirtilmeyebilir, eklenebilir veya fiyata dahil edilebilir. Sunulan oranlar %1, %10 ve %20. Uygun oranı kullanıcı seçer.
- Varsayılan geçerlilik 15 gündür. Tarihi ve süreyi düzenleyebilirsin.
- Sağ üstteki profil simgesinden işletme bilgilerini gir. Arşivde bir teklifi sola kaydırarak kopyalayabilir veya silebilirsin. Kopyalarken müşteri adı ve not temizlenir.
- PDF bir fiyat teklifidir. Resmî fatura veya e-Arşiv belgesi düzenlenmez.

## Türkçe ses tanıma

Sesli girişin tek sağlayıcısı iOS’un **Apple Speech** çerçevesidir. Ek bir SDK, ücretli yapay zekâ API’si, API anahtarı veya uygulamaya ait bir ses sunucusu gerekmez. Tanıma dili Türkçedir (tr-TR). Seçili iş alanındaki hizmet adları, alternatif söylenişler, ölçü birimleri ve fiyat ifadeleri Apple Speech’e ipucu olarak verilir.

- Varsayılan olarak desteklenen iPhone’larda cihaz içi tanıma zorunlu tutulur. Yerel Türkçe tanıma desteklenmiyorsa Apple’ın çevrimiçi hizmeti kullanılabilir. İnternet erişimi gerekebilir.
- **İşletmem → Apple Speech → Yalnızca iPhone’da** seçeneği sunucu kullanımını tamamen kapatır. Yerel destek yoksa uygulama mikrofonu açmadan metinle giriş önerir.
- Uygulama, kayıt sırasında hangi yolu kullandığını gösterir. Kayıt yarıda kalırsa kaynak metni, miktarları ve fiyatları kontrol et.

## Mimari ve gizlilik

- SwiftUI, iOS 17+, Apple Speech, AVFoundation, PDFKit ve UIKit. Üçüncü taraf paket yok.
- Mikrofon ve konuşma tanıma izni yalnızca sesli girişte istenir.
- İlk sürümde Türkçe kalem çıkarımı cihazdaki kurallara dayanır. Harici bir dil modeline veri gönderilmez. Uygulama ses kaydını ve kaynak metni arşivlemez.
- Teklifler ve kişisel fiyatlar farklı dosyalarda, uygulamanın Application Support dizininde dosya koruması ve atomik yazma ile saklanır. İşletme adı, iletişim bilgisi, cihaz içi tanıma tercihi ve son iş alanı UserDefaults içinde tutulur. Uygulama silinirse yerel kayıtlar kaybolabilir.
- Uygulama hedefi App ve Sources/TeklifCore altındaki kaynakları birlikte derler. Aynı çekirdek Swift Package Manager ile bağımsız test edilir.

## Kontroller

Proje kökünde Swift 5.9 veya daha yeni bir sürümle çalıştır.

~~~sh
swift test
./scripts/check.sh
~~~

İkinci komut macOS üzerinde imza gerektirmeyen iOS simülatör derlemesini de çalıştırır. Testler Swift paketi altındadır. Xcode’da uygulamayı açarken proje dosyasını seç.

### Cihazda kontrol listesi

- [ ] Mikrofon ve konuşma tanımaya izin ver, örneği söyle, kaydı bitir. Görünen miktar ve fiyatları kaynak metinle karşılaştır.
- [ ] “Yalnızca iPhone’da” açıkken uçak modunda dene. Cihaz destekliyorsa kayıt sırasında “iPhone’da” görünmeli. Desteklemiyorsa mikrofon açılmadan uyarı verilmeli.
- [ ] Mikrofonu reddet. Metinle giriş ve elle ekleme açık kalmalı.
- [ ] Bir fiyat kaydet, uygulamayı yeniden aç ve fiyat söylemeden aynı kalemi ekle. Kayıtlı fiyatı düzenle ve sil. Arşivdeki teklifin değişmediğini doğrula.
- [ ] Belirsiz bir fiyatı birim ve toplam olarak ayrı ayrı dene. PDF’te miktar ve tutarı karşılaştır.
- [ ] Eksik fiyatı düzelt. KDV dahil ve hariç seçeneklerini kontrol et.
- [ ] 15 kalem ekle, PDF’in sonraki sayfasında başlıkların ve toplamların okunabildiğini kontrol et.
- [ ] PDF’i Dosyalar’a kaydet. Uygulama yeniden açıldığında arşivden teklifi düzenle ve kopyala.

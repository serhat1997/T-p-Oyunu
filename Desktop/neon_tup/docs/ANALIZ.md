# Neon Tüp – Pazar Analizi, Tasarım Gerekçesi ve Gelir Stratejisi

Hazırlanma tarihi: 3 Aralık 2026. Pazar rakamları aşağıdaki kaynaklardan özetlenmiştir; senaryo tablolarındaki varsayımlar **tahmindir**, kendi AdMob/Play Console verilerinizle güncellenmelidir.

---

## 1. Özet

| Soru | Cevap |
|---|---|
| Ne yaptık? | Cam tüplerde sıvı/renk sıralama bulmacası, sonsuz seviye, günlük alışkanlık sistemleri, hibrit gelir (ödüllü + geçiş + banner + "reklamsız" satın alma) |
| Neden bu tür? | Tek dokunuşla öğrenilir, oturumlar kısa, reklam için doğal molalar var, pazar büyük ve kanıtlanmış |
| En büyük risk | Tür **çok kalabalık**; sade bir klon kolay kaybolur. Fark; cilalı görsel/ses, günlük meydan okuma + seri + çark + görevler, "Gizemli/Zor/Boss" seviyeleri, Türkçe-öncelikli mağaza sayfası ve disiplinli ASO ile yaratılır |
| Gelir beklentisi | Dürüst beklenti: gelir, günlük aktif kullanıcıya (DAU) neredeyse doğrusal bağlıdır. Bkz. bölüm 6 senaryoları |
| Yayın engeli | Yeni kişisel Play hesabı → 12 test kullanıcısıyla 14 gün kapalı test (bölüm 8) |

## 2. Pazar analizi

**Tür büyüklüğü.** Naavik'e göre "Sort" alt türü 2025'te yaklaşık 1 milyar indirmeye ulaştı (Match Pair'in ardından ikinci), yaklaşık 280 milyon dolar gelir üretti ve bir önceki yıla göre %176 büyüdü; bulmaca türüne yeni oyuncu çeken bir "giriş kapısı" işlevi görüyor. Aynı zamanda tür, yılların "Water Sort" mirasına dayanıyor ve 2020–23 arasında yaklaşık 800 "stack sort" klonu çıktığı bildiriliyor (Gamigion).

**Çıkarım:** Talep var ama "bir tane daha" yetmez. Rekabet avantajı **ürün cilası + alışkanlık sistemleri + mağaza optimizasyonu** ile kurulur. Büyük stüdyoların cilalı sort oyunları türün beklentisini yükseltti (Deconstructor of Fun); bu yüzden görsel/ses kalitesi ve "his" (haptik, animasyon, konfeti) bilinçli olarak yüksek tutuldu.

**Oyuncu tutma (retention) kıyasları.** GameAnalytics 2025 verilerine göre tüm mobil oyunların medyanı D1 ≈ %22, D7 ≈ %4; en iyi %10'luk dilimde D1 ≈ %40, D7 ≈ %12. Bulmaca türü genel ortalamanın üstünde seyrediyor (Mistplay/Segwise derlemesine göre yaklaşık D1 %32, D7 %12, D30 %5). İlk 5–15 dakikada değer anlaşılmazsa oyuncu gidiyor; bu yüzden ilk 3 seviye çok kısa ve ödüllendirici, seviye 1'de otomatik ipucu var.

**Reklam gelir yapısı.** Ödüllü video, en yüksek eCPM'li format; geçiş reklamları doğal molalarda, banner en düşük eCPM'li. ABD örneğinde Android'de ödüllü ≈ 16,5 $ eCPM, geçiş ≈ 14,1 $ (MAF). Gelişmekte olan bölgelerde (LATAM, MEA) eCPM'ler belirgin şekilde daha düşük (Appodeal). Bulmaca/mantık oyunlarında ödüllü + banner ağırlıklı kurgu, geçiş reklamı ağırlıklı kurguya tercih ediliyor (CAS). Türkiye için eCPM'lerin ABD'nin çok altında olacağını varsaymak gerekir.

## 3. Tasarım gerekçesi: "her gün girilen" oyun

Burada "bağımlılık" derken hedefimiz **sağlıklı bir alışkanlık döngüsü**: oyuncuya her gün geri dönmek için gerçek bir neden vermek (hedef, ilerleme, ödül), manipülatif kalıplar (sahte kıtlık, panik sayaçları, karanlık desenler) kullanmadan.

**Dört katmanlı döngü**

| Katman | Süre | Mekanik | Oyuncunun hissi |
|---|---|---|---|
| Çekirdek | 3–10 sn | Dokun → seç → dök, cam/sıvı animasyonu, ses, titreşim | "Tatmin edici" |
| Seviye | 1–3 dk | Yıldız hedefi (az hamle), tüp tamamlama kıvılcımı, konfeti, coin | "Bir tane daha" |
| Gün | Her gün | Giriş takvimi + seri (7. gün sandık), günlük meydan okuma, 3 günlük görev + bonus, ücretsiz çark | "Bugünün ödülünü kaçırmayayım" |
| Meta | Haftalar | Seviye haritası/dünyalar, boss seviyeleri, 13 başarım, tema koleksiyonu | "İlerliyorum / koleksiyonum büyüyor" |

**Zorluk eğrisi (kodda `specForLevel`).** 3 renkle başlar, 53. seviyede 12 renge çıkar. Her 5. seviye "Zor" (tek boş tüp, sadece ≤8 renkte), seviye 17'den itibaren periyodik "Gizemli" (üstü kapalı katmanlar), her 10. seviye "Boss" (çift ödül). Bazı seviyelerde tüpler farklı yükseklikte başlar. Her seviye bir çözücü ile **çözülebilirliği doğrulanarak** üretilir; aynı seviye her cihazda aynıdır (deterministik tohum). Çözücü ayrıca "hedef hamle" (yıldız) ve ipucu için kullanılır.

**Kasıtlı UX kararları**
- İlk 4 seviyede reklam yok; geçiş reklamı en erken 5. seviyeden sonra, en az 80 sn aralıkla ve yalnızca seviye sonu doğal molada.
- Ödüllü reklamlar **her zaman isteğe bağlı** ve oyuncuya net fayda sağlıyor: 2× coin, ipucu/geri alma, ekstra tüp, seri kurtarma, ekstra çark, bedava coin.
- "Takıldın" durumunda oyuncu cezalandırılmıyor: ücretsiz geri alma, ekstra tüp veya yeniden başla.
- Reklamsız satın alma banner + geçiş reklamlarını kaldırır; ödüllü reklamlar (oyuncunun seçimi) kalır.

## 4. Özellik → hedef metrik haritası

| Özellik | Hedeflenen metrik |
|---|---|
| Seviye 1 otomatik ipucu + kısa ilk seviyeler | D1 ↑, ilk oturum tamamlama ↑ |
| Günlük giriş takvimi + açılışta otomatik ödül penceresi | D1/D7 ↑, DAU/MAU ↑ |
| Seri (streak) + seri kurtarma (ödüllü reklam) | D7/D30 ↑, ödüllü reklam sayısı ↑ |
| Günlük meydan okuma (herkese aynı bulmaca) | Günlük dönüş ↑, sosyal konuşma potansiyeli |
| Günlük 3 görev + bonus | Oturum sayısı/gün ↑ |
| Şans çarkı (1 ücretsiz + reklamla ekstra) | Ödüllü reklam sayısı ↑ |
| Boss/Gizemli/Zor seviyeler | Uzun vadeli ilgi, D30 ↑ |
| Temalar (coin ile) | Coin harcama hedefi → coin değeri ↑ |

## 5. Gelir modeli

**Reklam yerleşimi ve sıklık**

| Format | Nerede | Kural |
|---|---|---|
| Ödüllü | 2× coin (seviye sonu), ipucu/geri alma doldurma, ekstra tüp, seri kurtarma, çark, mağazada bedava coin (günde 10) | Her zaman oyuncunun tercihi |
| Geçiş | Seviye sonu "Sonraki seviye"ye basınca | Seviye ≥ 5, her 2 galibiyette bir, min. 80 sn; "Reklamsız" satın alanlara gösterilmez |
| Banner | Ana menü, seviye haritası, oyun, mağaza (alta sabit, uyarlanabilir) | Oyun alanını kapatmaz; reklam yüklenmezse yer kaplamaz |

Sektör kılavuzları, oyuncuyu kaybetmeden gelir için reklamı doğal molalara koymayı ve ödüllü formatı öne çıkarmayı öneriyor (Sensor Tower, CAS). Frekanslar `lib/config.dart` içinden tek yerden ayarlanır; canlıda A/B ile ince ayar yapın.

**Uygulama içi satın alma.** v1.0'da yalnızca "Reklamsız" (tek seferlik). Önerilen fiyat: yerel pazarda 49–99 TL aralığında test edin. v1.1: başlangıç paketi ve coin paketleri (tüketilebilir ürünler).

**Ekonomi dengesi (varsayılan).** Seviye başına 15–25 coin (boss'ta 2×), günlük giriş 50–300 coin/eşya, görevler ~135 coin + bonus. Harcamalar: 3 geri alma = 45, 2 ipucu = 80, ekstra tüp = 120, temalar 400–1500. Amaç: oyuncu çoğu zaman ücretsiz ilerler ama zor seviyelerde "ipucu/tüp" ihtiyacı doğar → reklam izlemek ya da coin biriktirmek mantıklı seçenek olur.

## 6. Gelir senaryoları (örnek, tahmindir)

Varsayımlar (Türkiye ağırlıklı trafik için **temkinli kabul**): DAU başına günlük 3 ödüllü + 4 geçiş + ~40 banner gösterimi; eCPM: ödüllü 4 $, geçiş 1,5 $, banner 0,15 $. DAU başına günlük gelir ≈ 3×4/1000 + 4×1,5/1000 + 40×0,15/1000 ≈ **0,024 $**.

| DAU | Günlük gelir | Aylık gelir |
|---|---|---|
| 500 | ≈ 12 $ | ≈ 360 $ |
| 2.000 | ≈ 48 $ | ≈ 1.440 $ |
| 5.000 | ≈ 120 $ | ≈ 3.600 $ |
| 20.000 | ≈ 480 $ | ≈ 14.400 $ |

Yorum: Tier-1 ülkelerden gelen kullanıcı, aynı etkileşimle birkaç kat daha fazla kazandırır; bu yüzden İngilizce mağaza sayfası ve ek diller (ES, PT, DE, RU, ID, AR) önceliklidir. Gerçek eCPM'leri 2 haftalık AdMob raporundan alıp tabloyu güncelleyin. Reklamsız satın alma dönüşümü genelde düşüktür; ana gelir ödüllü reklamdan beklenmelidir.

## 7. KPI hedefleri (soft launch)

| Metrik | Alt sınır | Hedef |
|---|---|---|
| D1 | %25 | %35+ |
| D7 | %8 | %12+ |
| D30 | %3 | %5+ |
| Ödüllü reklam / DAU / gün | 1,5 | 3+ |
| Ödüllü katılım oranı (reklamı gören oyuncu) | %30 | %50+ |
| Seviye 1→10 tamamlama | %60 | %75+ |
| Ort. oturum sayısı / gün | 2 | 3+ |

Ölçüm için v1.1'de Firebase Analytics + Crashlytics ekleyin (v1.0'da derleme riskini azaltmak için kasıtlı olarak yok).

## 8. Yayın planı

1. **Hesap:** Play Console geliştirici hesabı. 13 Kasım 2023 sonrası açılan **kişisel** hesaplarda, üretime çıkmadan önce **en az 12 test kullanıcısıyla 14 gün kesintisiz kapalı test** zorunlu (Google Play Yardım). Organizasyon hesabı bu şarttan muaf. Testçileri hemen toplayın, 14 günlük sayaç ancak 12 kişi kayıt olunca başlar.
2. **Hazırlık:** gizlilik politikası sayfası, Data safety formu, AdMob hesabı + 3 reklam birimi, `remove_ads` ürünü, imzalama anahtarı, `--aab` paketi.
3. **Soft launch:** önce Türkiye (+ 1–2 küçük İngilizce ülke); D1/D7, ödüllü katılım, çökme oranı izlenir.
4. **ASO (TR):** başlık "Neon Tüp: Sıvı Sırala – Renk Bulmacası"; anahtar kelimeler: sıvı sırala, renk sırala, tüp bulmaca, su sıralama, zeka oyunu, beyin oyunu. **ASO (EN):** "Neon Tube: Water Sort Puzzle", color sort, liquid sort, brain teaser.
5. **Mağaza görselleri:** `store/` klasöründeki ikon ve öne çıkan görsel hazır; ekran görüntülerinde kısa mesajlar ("Gizemli seviyeler", "Her gün ödül", "Meydan oku") kullanın.
6. **Büyüme:** kısa dikey video kreatifleri (sıvı dökme ASMR + "çözebilir misin?" kancası), önce organik; ücretli edinimde yalnızca LTV > CPI kanıtlandığında ölçekleyin.

## 9. Riskler ve azaltma

| Risk | Azaltma |
|---|---|
| Doymuş tür / keşfedilememe | Güçlü ilk izlenim, ASO, yerel dil avantajı, kısa video kreatifleri |
| Düşük eCPM (TR trafiği) | Çoklu dil, mediation (AppLovin/Unity/Meta) ile v1.2'de eCPM artışı, tier-1 hedefleme |
| Reklam politikası ihlali | Ödüllü reklamlar isteğe bağlı, kazara tıklama alanı yok, kendi reklamınıza tıklamayın, UMP izin formu entegre |
| Oyuncu reklamdan bunalır | Sıklık sınırları config'te, reklamsız satın alma, A/B ile ayarlama |
| İlk derlemede ortam sorunları | `tools/build_apk.py` + README sorun giderme; hata çıktısı ile hızlı destek |

## 10. Yol haritası

- **v1.1:** günlük hatırlatma bildirimi ("ödülün hazır / serin tehlikede"), Firebase Analytics + Crashlytics, renk körü modu (sembol kaplaması), coin/başlangıç paketi IAP, Google Play Oyunları bulut kaydı
- **v1.2:** mediation, ek diller, sezonluk etkinlikler/temalar, liderlik tablosu (en az hamleyle günlük meydan okuma)
- **v1.3:** yeni mekanikler (kilitli tüp, buz, konveyör), haftalık turnuva, takım/arkadaş davet ödülü

---

## Kaynaklar

- GameAnalytics 2025 benchmark özeti (D1/D7 medyan ve üst dilim): https://investgame.net/wp-content/uploads/2026/01/2026-01-20-Mobile_retention_benchmarks_2026.pdf
- Bulmaca/match türü retention özeti (Mistplay verisine atıfla): https://segwise.ai/blog/mobile-gaming-app-user-retention-strategies
- Naavik – Sort alt türü 2025 indirme/gelir: https://naavik.co/digest/how-niche-subgenres-are-reshaping-the-mobile-puzzle-market/
- Gamigion – Sort türünün gelişimi ve klon sayısı: https://www.gamigion.com/how-did-sort-puzzle-dominate-hybrid-casual/
- Deconstructor of Fun – Sort bulmacaları: https://www.deconstructoroffun.com/blog/2026/2/6/sort-puzzles-how-a-new-subgenre-is-born
- Prado/TopOn – ödüllü vs geçiş reklam payları: https://prado.co/post/rewarded-video-holds-the-crown-but-interstitial-ads-are-catching-up
- MAF – ABD Android/iOS eCPM örnekleri: https://maf.ad/en/blog/rewarded-ads-stats/
- Appodeal eCPM raporu (bölgesel fark): https://appodeal.com/the-mobile-ecpm-report-updated-q4-2024-view
- CAS – hibrit monetizasyon pratik rehberi: https://cas.ai/blog/hybrid-monetization-in-mobile-games-a-practical-guide/
- Sensor Tower – retention'ı bozmadan reklam gelirleri: https://sensortower.com/blog/best-mobile-game-monetization-retention-practices
- Google Play Yardım – yeni kişisel hesaplar için test şartı: https://support.google.com/googleplay/android-developer/answer/14151465

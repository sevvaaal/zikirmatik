<div align="center">

<img src="docs/icon.png" width="112" alt="Zikirmatik uygulama ikonu">

# Zikirmatik

Tesbih halkalı, sade bir iOS zikir sayacı.<br>
Zikirlerini sayar, namaz tesbihatını adım adım yaptırır, her günün kaydını tutar.

![iOS 17+](https://img.shields.io/badge/iOS-17%2B-14604B)
![SwiftUI](https://img.shields.io/badge/SwiftUI-14604B)
![SwiftData](https://img.shields.io/badge/SwiftData-14604B)

</div>

<table>
  <tr>
    <td width="25%"><img width="200" src="docs/screenshots/zikir.png" alt="Zikir sayacı: 33 tanelik halkada 21. zikir"></td>
    <td width="25%"><img width="200" src="docs/screenshots/tesbihat.png" alt="Namaz tesbihatı: ikinci adım, Elhamdülillah"></td>
    <td width="25%"><img width="200" src="docs/screenshots/esma.png" alt="Esmâ-ül Hüsnâ: El-Vehhâb"></td>
    <td width="25%"><img width="200" src="docs/screenshots/gecmis.png" alt="Geçmiş: günlük hedef, seri ve son 7 gün grafiği"></td>
  </tr>
  <tr>
    <td align="center"><b>Zikir</b></td>
    <td align="center"><b>Tesbihat</b></td>
    <td align="center"><b>Esmâ</b></td>
    <td align="center"><b>Geçmiş</b></td>
  </tr>
</table>

## Özellikler

**Zikir**
- Her dokunuşta bir tanesi dolan tesbih halkası
- Arapçası, okunuşu ve anlamıyla hazır zikirler, istersen kendi zikrini ekleme ve düzenleme
- Her zikir kaldığı yeri hatırlar; başka zikre geçip dönünce sayın durur
- 33, 99, 100, 500, 1000, özel sayı ya da sınırsız hedef
- İleri veya geri sayım, yanlış dokunuş için geri alma
- Tesbihle çektiklerini elle ekleme
- Cami modu: ses çıkmaz, ekran kararır, ekranın her yeri sayar

**Namaz tesbihatı**
- 33 Sübhanallah, 33 Elhamdülillah, 33 Allahu Ekber ve tehlil sırayla gelir
- Adım dolunca kendiliğinden sonrakine geçer, yarım kalırsa kaldığı yerden sürer
- Uzun aradan sonra devam mı, baştan mı diye sorar; önceki adıma dönülebilir

**Esmâ-ül Hüsnâ**
- 99 isim; Arapçası, anlamı ve ebced değerine dayanan geleneksel zikir sayısıyla
- İsim ya da anlamla arama ("kabid" yazınca "El-Kâbıd" bulunur)

**Geçmiş**
- Günlük hedef, kesintisiz gün serisi ve son 7 günün grafiği
- "40 günde 10.000 salavat" gibi uzun vadeli hedefler; ilerleme sayaç ekranında da görünür
- Tamamlanan turların listesi
- Gece geç çekenler için ayarlanabilir gün başlangıcı

**Kişiselleştirme**
- Zümrüt, lacivert, bordo, kahve ve zeytin temaları, koyu mod
- Gün doğumundan geceye saate göre renk değiştiren gökyüzü zemini
- Titreşim, ses ve günlük hatırlatıcı; günün hedefi dolduysa hatırlatmaz

<div align="center">
<img src="docs/screenshots/zikir-koyu.png" width="260" alt="Koyu modda zikir sayacı">
&nbsp;&nbsp;
<img src="docs/screenshots/ayarlar.png" width="260" alt="Ayarlar: tema, titreşim ve ses seçenekleri">
</div>

## Gizlilik

Hesap açmak gerekmez. Uygulama internete bağlanmaz; zikirlerin ve ayarların cihazında saklanır. İstersen Ayarlar'dan tek dosyalık yedek alır, başka telefonda geri yüklersin.

## Kurulum

Xcode 16 veya üstü gerekir. Harici bağımlılık yoktur.

```bash
git clone https://github.com/sevvaaal/zikirmatik.git
cd zikirmatik
open zikirmatik.xcodeproj
```

Xcode'da bir simülatör seçip <kbd>⌘</kbd> <kbd>R</kbd> ile çalıştır. Kendi iPhone'una kurmak için **Signing & Capabilities** bölümünden kendi geliştirici ekibini seç.

## Proje yapısı

| Dosya | Görevi |
| --- | --- |
| `zikirmatikApp.swift` | Uygulama girişi ve sekmeler |
| `CounterView.swift` | Zikir sayacı |
| `DhikrPickerView.swift` | Zikir seçme ve ekleme |
| `DhikrLibrary.swift` | Hazır zikirler ve tesbihat adımları |
| `TesbihatView.swift` | Namaz tesbihatı |
| `EsmaulHusna.swift`, `EsmaulHusnaView.swift` | 99 isim ve ekranı |
| `HistoryView.swift` | Geçmiş, hedef ve grafik |
| `SettingsView.swift` | Ayarlar |
| `GuideView.swift` | Kullanım kılavuzu |
| `QuietModeView.swift` | Cami modu |
| `LongGoalViews.swift` | Uzun vadeli hedefler |
| `Sky.swift` | Saate göre gökyüzü renkleri |
| `AppDay.swift` | Gün hesabı |
| `Backup.swift` | Yedek alma ve geri yükleme |
| `Counting.swift` | Üç sayacın sayım kuralları |
| `Models.swift` | SwiftData modelleri |
| `Services.swift` | Titreşim, ses, istatistik ve hatırlatıcı |
| `Theme.swift` | Renkler, yazı tipleri ve ortak bileşenler |

Sayım, gün hesabı, yedek ve renk okunurluğu testleri `zikirmatikTests` klasöründe; Xcode'da <kbd>⌘</kbd> <kbd>U</kbd> ile çalışır.

Arayüz SwiftUI, kayıtlar SwiftData, grafik Swift Charts ile yapıldı.

# Apple'ın bilgi isteğine cevap

Metin, bu klasördeki son koda göre yazıldı. Ayarlar'daki destek ve gizlilik bağlantıları 24 Aralık'ta yüklenen 1.0 (1) içinde yok; önce yeni yapıyı yükle.

## Cevap (İngilizce)

Aynı metni iki yere yapıştır: App Review'a cevap ve App Review Information > Notes. Videoyu ikisine de ekle.

```text
Hello,

Thank you for reviewing Zikirmatik. Here is the information you requested.

1. SCREEN RECORDING
A recording made on a physical iPhone is attached. It starts with launching the app and shows the typical user flow. The app has no account registration or login, no content shared between users, and no paid content, so there are no such flows to show.

2. PURPOSE AND AUDIENCE
Zikirmatik is a digital prayer-bead counter for Turkish-speaking Muslims who practice dhikr, the repetition of short phrases of remembrance. It replaces a physical bead string or clicker. It solves the problem of losing count: each phrase remembers where the user stopped, a mistaken tap can be undone, and daily totals and long-term goals are kept. It also guides the user through the phrases said after prayer and lists the 99 names of Allah with their meanings.

3. SETUP AND MAIN FEATURES
No login, setup or sample files are needed. The interface is in Turkish.
- First launch: a short guide appears. Swipe through it or tap "Atla" (Skip).
- "Zikir" tab: tap the bead ring to count. The top-left button selects a phrase or adds a custom one. The target button at the top right sets the goal. "Geri al" undoes a tap. The moon button opens a silent, dark counting mode; long-press to leave it.
- "Tesbihat" tab: guided counting after prayer, in four steps (33 + 33 + 33 + a closing phrase).
- "Esmâ" tab: the 99 names with meanings. "Liste" opens a searchable list.
- "Geçmiş" tab: daily goal, streak, seven-day chart, long-term goals and history.
- "Ayarlar" tab: color themes, sound and vibration, optional daily reminder, backup to a file and restore, support by email, privacy policy, and deletion of all data.
Notification permission is requested only when the user turns on the daily reminder ("Günlük hatırlatıcı").

4. EXTERNAL SERVICES
None. The app makes no network requests and uses no third-party SDKs, analytics, advertising, authentication, payment or AI services. It uses only Apple frameworks. Data is stored on the device, and reminders are local notifications. In Settings, the support button opens an email draft and the privacy link opens a web page in the browser.

5. REGIONAL DIFFERENCES
None. Features and content are the same in all regions. The interface is in Turkish everywhere.

6. REGULATED INDUSTRY AND THIRD-PARTY MATERIAL
The app does not operate in a highly regulated industry. Its religious content consists of traditional phrases and the 99 names of Allah. The app uses Apple's system fonts and sounds.

7. IN-APP PURCHASES
None. The app is free, with no in-app purchases, subscriptions or ads.

Custom phrases typed by the user are kept on the device and are never shared with other users.

Best regards
```

### Görseller için ek cümle

6. maddenin sonuna, **yalnızca doğruysa**, şunu ekle:

> The bead illustrations and the app icon were made for this app, and I hold the rights to use them.

Görselleri hazır bir siteden aldıysan bunun yerine sitenin adını ve lisansını yaz.

## Video

Simülatör kaydı kabul edilmez; gerçek iPhone gerekir. Yaklaşık iki dakika yeter.

**Çekmeden önce**
1. iPhone'u en son iOS sürümüne güncelle.
2. Yeni yapıyı TestFlight'tan kur. Uygulama telefonda varsa önce Ayarlar > Yedek al ile yedekle, sonra sil; böylece ilk açılış da görünür.
3. Rahatsız Etme'yi aç, ekranda özel bir şey kalmasın.
4. Denetim Merkezi'nden ekran kaydını başlat ve ana ekrana dön.

**Çekim sırası**
1. Ana ekrandan Zikirmatik'i aç. Kılavuzda bir iki sayfa kaydır, "Atla"ya dokun.
2. **Zikir:** Sol üstten Sübhanallah'ı seç, sağ üstten hedefi 33 yap. Turu bitirene kadar dokun, bir kez "Geri al"a bas.
3. Aynı listeden "Yeni zikir ekle" ile bir zikir ekle.
4. Ay düğmesiyle cami modunu aç, birkaç kez dokun, basılı tutup çık.
5. **Tesbihat:** Birkaç kez dokun, "Atla" ile dört adımı göster.
6. **Esmâ:** Birkaç kez dokun, "Liste"yi aç ve "vehhab" ara.
7. **Geçmiş:** Günlük hedefi ve grafiği göster, "Hedef ekle" ile bir hedef kaydet.
8. **Ayarlar:** Temayı değiştir, "Günlük hatırlatıcı"yı aç ve bildirim iznini ver. Ekranı en alta kadar kaydır; yedek, destek, gizlilik ve silme bölümleri görünsün.
9. Kaydı durdur.

## Gönderme sırası

1. Yeni yapıyı yükle; yapı numarası 1 kullanıldığı için 2 olmalı.
2. Yapıyı TestFlight'tan iPhone'da dene ve videoyu çek.
3. App Store Connect'te 1.0 sürümünde yapıyı 2 ile değiştir; ekran görüntülerini ve metinleri bu klasördekilerle güncelle.
4. Cevabı ve videoyu Notes alanına ekle, kaydet.
5. App Review mesajına aynı cevabı ve videoyu gönder, sonra sürümü yeniden incelemeye yolla.

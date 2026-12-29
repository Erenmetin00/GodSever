# Faz 3 oyun testi: 5 kişi, kişi başı 15 dakika

**Durum: henüz oynanmadı.** Bu belge yalnızca testin nasıl yapılacağını anlatır, hiçbir sonuç içermez.

Cevaplanacak soru: *5 kişiden en az 4'ü, 15 dakika içinde kendi başına en az 3 farklı kombo buluyor mu?* Beş kişi sorunları gösterir, yüzde vermez. Sonucu "5 kişiden 4'ü" diye yazın, "%80" diye değil.

## 1. Kimler

- Mümkünse aksiyon oyunu oynayan 3, az oynayan 2 kişi. Oyunu daha önce görmüş olanı seçmeyin; seçerseniz not edin.
- Herkes ayrı ve yalnız oynar. Sırası gelmeyen kişi izlemez, yoksa komboları başkasından öğrenir.
- Kişi başına 35 dakika ayırın: 5 hazırlık, 15 oyun, 10 konuşma, 5 not.

## 2. Hazırlık

1. Oyunu kayıt açık başlatın. Proje klasöründe, PowerShell 7 ile:
   ```
   pwsh tools/export_release.ps1
   build\windows\godsever.exe -- --playtest-log
   ```
   `--playtest-log` yazılmazsa bu sürüm hiçbir şey kaydetmez.
2. **Önce kendiniz iki dakika deneyin.** Birkaç kombo yapın, oyunu Alt+F4 ile kapatın ve `%APPDATA%\Godot\app_userdata\GODSEVER\playtest\` klasöründe yeni bir `combos_<zaman>.json` dosyası oluştuğunu görün. Dosya yoksa teste başlamayın.
3. Oyun kumandasını ve sesi kontrol edin. Klavye ve fare de olur; hangisinin kullanıldığını not edin.
4. Aşağıdaki tuş kartını yazdırın. Komboları karta **yazmayın**.
5. Her kişi için oyunu yeniden başlatın. Her başlatma ayrı bir dosya açar.

| | Kumanda (Xbox) | Klavye / fare |
|---|---|---|
| Yürü / bak | Sol / sağ çubuk | WASD / fare |
| Hafif saldırı | X | Sol tık |
| Ağır saldırı (basılı tutulabilir) | Y | Sağ tık |
| Zıpla | A | Boşluk |
| Atıl | B | Sol Shift |
| Savun | LB | Sol Ctrl |
| Silah sanatı | RB | E |
| İnfaz | LT + A | F |
| Hedefe kilitlen | R3 | Tab veya orta tık |

## 3. İzin

Başlamadan önce okuyun ve sözlü ya da yazılı "evet" alın:

> "Oyunu test ediyoruz, seni değil. Oyun, hangi saldırıları yaptığını bu bilgisayarda bir dosyaya yazar. Adın dosyada yer almaz, internete bir şey gönderilmez. Ben de not alacağım. İstediğin an, sebep söylemeden bırakabilirsin; o zaman istersen kaydını sileriz."

- "Evet" yoksa kayıt yapmayın: oyunu `--playtest-log` olmadan açın.
- Ekran, ses veya yüz kaydı almak isterseniz bunun için ayrıca izin isteyin.
- 18 yaşından küçükler için velisinin izni gerekir.
- Notlarda ad yerine K1–K5 kullanın.
- Ekranda hızlı parlamalar olabilir. Işığa duyarlı epilepsisi olan kişi oynamasın; bunu baştan sorun.

## 4. Oturum

**Söyleyin:**

> "Bu bir dövüş odası. Şekiller geçici, onları değerlendirme. Tuşlar kartta. Yerdeki halkaya girince dövüş başlar. 15 dakikan var; dövüşmenin farklı yollarını dene. Aklından geçeni sesli söylersen çok yardımcı olur. Ben cevap vermeyeceğim ama her şeyi not ediyorum."

Kronometreyi kişi ilk kez hareket edince başlatın.

**Söylemeyin:**

- "Kombo", "3 tane bul", "havaya kaldır", "basılı tut", "şimdi zıpla". Aranan şeyi söylerseniz test geçersiz olur.
- "Güzel!", "Az kaldı", "Şunu denedin mi?"
- Oyunu savunmayın ve açıklamayın.

**Soru gelirse:** "Sence ne olur? Dene." Yalnızca oyun takılırsa, kumanda çalışmazsa veya kişi 2 dakikadan uzun süre hiç ilerleyemezse yardım edin. Yardımı saatiyle yazın.

15 dakika dolunca: "Süre doldu, teşekkürler." Oyunu Alt+F4 ile kapatın ve yeni dosyanın adını hemen forma yazın.

## 5. Ne yazılacak

Yorum değil, gördüğünüzü yazın: "üç kez kalkana vurdu, sonra arkasına geçti", "kalkan kötü" değil.

| Dakika | Ne oldu | Kişinin sözü |
|---|---|---|
| | | |

Özellikle bakın:

- Yeni bir saldırı dizisini ilk ne zaman yaptı? Bilerek mi, rastgele mi? (Bilerek: tekrar ediyor veya söylüyor.)
- Basılı tutmayı, havaya kaldırmayı, havada saldırmayı, infazı buldu mu? Kaçıncı dakikada?
- Nerede "bastım ama olmadı" dedi?
- Neyden hasar aldı ve sebebini anladı mı? Kalkanlı düşmanı nasıl aştı?
- **Yere düşen düşmanı hiç ayağa kalkamadan sürekli havada veya yerde tuttu mu?** Bilinen bir hata; hangi saldırılarla olduğunu yazın.
- Ne zaman güldü, sıkıldı, sinirlendi?

## 6. Oyundan sonra

Bu sırayla sorun. Puan konuşmadan önce gelir, çünkü konuşma puanı değiştirir.

1. "Dövüşmek nasıldı? 1 ile 7 arasında bir sayı." (1 = çok kötü, 7 = çok iyi)
2. "Ne yaptığını bir arkadaşına nasıl anlatırdın?"
3. "Hangi saldırı dizilerini hatırlıyorsun? Gösterir misin?" (Göstermesi sayıma **girmez**, süre bitti.)
4. "Ne zaman istediğin olmadı?"
5. "Seni en çok ne zorladı? Haklı mıydı?"
6. "Bir şeyi değiştirebilsen ne olurdu?"

Kombo sözünü ilk kez şimdi kullanabilirsiniz.

## 7. Nasıl sayılır

**Bir kombo:** arka arkaya, hepsi başarılı olan **en az 3 farklı** hareket. Saldırı isabet ederse başarılıdır; tam zamanında kaçış, tam zamanında savunma ve infaz da harekettir. Dizi şunlarla biter: ıska, 45 kare (0,75 saniye) saldırısız geçmesi veya dizide zaten olan bir hareketin tekrarı.

**Farklı kombo:** biri diğerinin başlangıcıysa ikisi **bir** sayılır.

| Örnek | Sayı |
|---|---|
| Hafif 1 – Hafif 2 – Hafif 3 | 1 |
| Aynısı, ardından Hafif 4 | hâlâ 1, ilkinin devamı |
| Kaldıran saldırı – Hava 1 – Hava 2 | 2 |
| Hafif 1 – Hafif 2 – Dönen saldırı | 3 |
| Hafif 1 – Hafif 2 | sayılmaz, 2 hareket |

Oyun bunu kendisi sayar. JSON dosyasında:

- `different_combos`: farklı kombo sayısı
- `combos`: hangileri, kaç kez (`times`), ilk kez kaçıncı saniyede (`first_at_seconds`)
- `minutes`: oynanan süre

Kurallar:

1. `first_at_seconds` değeri **900'den büyük** olanları (15. dakikadan sonra) saymayın. Saat oyun açılınca başlar; kişi geç başladıysa farkı ekleyin.
2. Kendi notunuzla karşılaştırın. Büyük fark varsa kaydı değil, farkı rapor edin.
3. Kayıt yoksa veya bozuksa nottan sayın ve bunu yazın.
4. Kaydedilen dizi rastgele de yapılmış olabilir. Kabul ölçütü "bulmak" dediği için kayıttaki her dizi sayılır; **bilerek** yapılanların sayısını ayrıca yazın.
5. Bir kombo sözünüzle veya yardımınızla bulunduysa saymayın.

| Kişi | Cihaz | Tür deneyimi | Dakika | Dosya | Farklı kombo (kayıt) | Bilerek (not) | Puan 1–7 | Yardım? |
|---|---|---|---|---|---|---|---|---|
| K1 | | | | | | | | |
| K2 | | | | | | | | |
| K3 | | | | | | | | |
| K4 | | | | | | | | |
| K5 | | | | | | | | |

**Geçti:** en az 4 kişinin "Farklı kombo (kayıt)" sayısı 3 veya daha fazla. Aksi halde geçmedi.

Erken bırakan kişi "bulamadı" sayılır, ama teknik sebeple yarım kalan oturumun yerine yeni bir kişi alınır. Kişileri sonuca bakarak değiştirmeyin. Sonuç hoşunuza gitmese de ölçütü test sırasında değiştirmeyin.

## 8. Sonra

- Beş dosyayı ve notları birlikte saklayın. Klasörü paylaşmadan önce içinde ad olmadığına bakın.
- Aynı soruna takılan 2 veya daha fazla kişi varsa bu bir iş kaydıdır.
- Rapora şunları yazın: tarih, sürüm (`git rev-parse --short HEAD`), tablo, sonuç, en önemli 3 sorun ve test edilmeyenler.

# GODSEVER — Phase 3 Raporu: İleri Savaş Sistemi ve Animasyon

Tarih: 2026-12-30 · Dal: `feature/phase-03` · Durum: **teknik kısmı tamam, senin oynamanı ve onayını bekliyor.** 5 kişilik oyun testi yapılmadı.

Oynamak için: `build\windows\godsever.exe`

## 1. Özet

Greatsword'ün 16 saldırısı, şarj, plunge, Weapon Art ve Sever oynanabilir. İki yeni düşman (Shieldbearer, Lancer), üç dalga, yumuşak hedefleme, Defiance sıralaması, basit kayıt ve animasyonlu bir Kael var. Model, klipler, efektler ve sesler geçicidir (G1 ve altı).

**Bu içeriği henüz hiç kimse oynamadı.** Bütün yeni sayılar ilk tahmindir.

## 2. Kabul kriterleri

| Kriter | Sonuç | Kanıt |
|---|---|---|
| Tüm cancel birleşimleri test edildi | **Karşılandı** | 38514 durumun hepsi, 60 ve 120 Hz |
| Simülatör sonsuz kombo bulmuyor | **Karşılandı, kanıt değil** | Düzeltilmiş kodda 638.256 hamle denendi, sonsuz kombo çıkmadı. Düşmanın yerde veya havada kaldığı en uzun süre 431 kare (yaklaşık 7 sn) |
| 5 kişiden 4'ü 15 dakikada en az 3 kombo buluyor | **Yapılmadı** | Senin yapman gerekiyor: [oyun testi kiti](docs/phases/phase_3/playtest_kit.md) |
| Frame verisi ve klipler bütün saldırılarda tutuyor | **Karşılandı** | 16 saldırıda süre eşit; vuruş yoluyla fark 0,00 cm, en çok 0,13 derece |

Aramanın sınırı: ilk 3-4 hamlenin tüm birleşimleri denendi, daha derinde yalnız bir örneklem izlendi. 120 Hz, guard, parry, Sever, feint ve düşman grupları aranmadı (K-36, [ayrıntı](docs/phases/phase_3/qa.md)).

## 3. Testler

`pwsh tools/run_tests.ps1` birleşik kodda iki kez çalıştırıldı, ikisi de **tamamen yeşil**, bekleyen test yok. Boş bilgisayarda 75 saniye sürüyor.

- Linter: 412 script, 0 hata, 0 uyarı; frame verisi: 26 aksiyon, 0 hata.
- Birim testleri 323/323; bütün entegrasyon ve kabul testleri geçti.
- Aynı girdiyle aynı sonuç: düello ve karışık dövüş, 4 ayrı işlemde 100'er tekrar, hepsi özdeş.
- Test aracının hataları yakaladığı kontrol edildi: 21/21 (son küçük eklemeden önce).
- Release derlemesi 12 saniye açık tutuldu ve kapatıldı: hata yok. Oyun testi kaydı release sürümünde dosya yazıyor; gerçek bir komboyu kaydettiği orada denenmedi.

## 4. Birleştirirken bulunan ve düzeltilen kusurlar

1. **Dokuz sonsuz kombo.** Juggle ağırlığı, düşman tek tick ayakta durunca siliniyordu; düşman aynı anda yeniden fırlatılabiliyordu. Artık 30 kare kesintisiz serbest durması gerekiyor. Dokuzu da 60 ve 120 Hz'de en geç 385 karede kırılıyor (D-61).
2. Arenadan çıkan düşman saldırı sırasını elinde tutuyordu.
3. Her düşman gelişinde yeni bir uyarı görseli yaratılıyordu; artık dövüşten önce hazırlanıyor.
4. Takla klibinde sağ dirsek bir karede ters dönüyordu.
5. İki test, kodla ilgisiz sebeplerle ara sıra düşüyordu.

## 5. Performans

Release, 1920×1080, V-Sync kapalı, RX 6700 XT, Ryzen 5 5500, commit 03f289a. Ölçüm sırasında Roblox açık ama boştaydı.

**Asıl ölçüm** (8 düşman, üç tür karışık, efektler açık, 60 Hz, 10 sn ısınma + 60 sn): kare p99 2,44 ms, en kötü 6,74 ms (sınır 16,7). En yavaş fizik adımı 2,27 ms (sınır 5,5). Dövüş sırasında shader derlemesi 0.

Karşılaştırma için 4 + 20 saniyelik, ayar başına tek ölçümler:

| | Fizik adımı, en yavaş | Düşman yaratma, en kötü | Kare p99 / en kötü |
|---|---|---|---|
| Karışık 8 düşman, 60 Hz | 1,98 ms | 0,43 ms | 2,49 / 5,09 ms |
| Karışık 8 düşman, 120 Hz | 2,16 ms | 0,41 ms | 2,73 / 10,29 ms |
| Dalga (havuzdan gelen düşman), 60 Hz | 2,01 ms | 0,17 ms | 2,00 / 5,68 ms |
| Dalga, 120 Hz | 1,98 ms | 0,15 ms | 2,02 / 6,99 ms |
| 8 Levy (Phase 2 ile aynı dövüş), 60 Hz | 3,38 ms (önce 5,01) | 0,56 ms (önce 3,70) | 2,27 / 9,72 ms (önce 1,81 / 5,90) |
| 8 Levy, 120 Hz | 2,72 ms (önce 2,93; sınır 2,75) | 0,42 ms (önce 2,09) | 2,43 / 8,76 ms (önce 1,87 / 3,94) |

Dövüş ortasında düşman yaratma sorunu çözüldü (K-26). Kareler Phase 2'ye göre biraz pahalılaştı. Büyük olasılıkla sebep animasyonlu Kael ve yeni göstergeler, ama tek tek ölçülmedi. 120 Hz artık sınırın içinde, ama 8 Levy'de ancak ucu ucuna; 60 Hz kararı değişmiyor.

Yazılım gecikmesi (200 olay): 60 Hz'de ortalama 9,5, en kötü 18,8 ms. 120 Hz'de 5,2 ve 10,0 ms. Ekrana kadar olan gerçek gecikme hâlâ ölçülmedi (K-01).

## 6. Dış paketler

| Paket | Karar | Sebep |
|---|---|---|
| Combat Simulator v2 | Alınmadı | Hesapları doğru, ama linter aynı kontrolleri yapıyor; dövüşleri uydurulmuş oyuncu olasılıklarına dayanıyor. DPS bulgusu kullanıldı ([inceleme](docs/phases/phase_3/combat_simulator_review.md)) |
| Blender Tools v0.2.0 | Alınmadı | Yerinde oynayan kliplerdeki ağırlık aktarımını hata vermeden siliyor; klip süresini ve vuruş yolunu denetlemiyor; GPL lisanslı ([inceleme](docs/phases/phase_3/blender_tools_review.md)) |

## 7. Bilinen eksikler

Tam liste: [KNOWN_ISSUES](docs/KNOWN_ISSUES.md).

**Test edilmedi:** insan eliyle oynanış, seslerin kulakla kontrolü, gerçek gamepad ve titreşim, renk körü bir oyuncu, başka bilgisayarlar.

**Açık:** 2 m genişliğinde koridorda Kael hedefi hâlâ kapatıyor. Fırlatılma, guard'da vuruş alma, yan yürüme ve durma gibi hareketlerin kendi klibi yok.

## 8. Oynarken bakılacaklar

1. **Koşarken Heavy:** Kilit yokken artık Cleave değil Breach çıkıyor ve koşarken şarj başlamıyor.
2. Şarjın süresi ve ağırlığı; dash veya zıplamayla taşınması.
3. Sever: menzil, 75 kare uzunluk, kamera, 30. kareden sonra atlanabilmesi.
4. Fırlatılan düşmanın ne zaman düştüğü (30 karelik kural).
5. Shieldbearer'ın kalkan dayanıklılığı (70) ve Lancer'ın atılışı.
6. Kilitliyken kameranın yana kayması ve havada geri çekilmesi.
7. Yeni sesler.

Dalgalar: odanın güneyindeki halkaya gir. Sever: canı azalmış düşmanın yanında F.

## 9. Bekleyen kararlar

- Koşarken Heavy: Breach mi, Cleave mi? (K-32)
- Gauntlets'in stagger değeri Greatsword'ü geçiyor (K-29); Gauntlets yapılmadan önce.
- Phase 3 yorumlarının onayı (D-49 ile D-54, D-61).

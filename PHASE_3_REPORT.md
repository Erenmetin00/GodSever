# GODSEVER — Phase 3 Raporu: İleri Savaş Sistemi ve Animasyon

Tarih: 2026-12-30 · Dal: `feature/phase-03` · Durum: **TASLAK. Tamamlanmadı, onaya hazır değil.**

`BEKLİYOR` yazan satırlar henüz ölçülmedi veya çalıştırılmadı.

## 1. Özet

Greatsword'ün 16 saldırısı, şarj, plunge, Weapon Art ve Sever oynanabilir. İki yeni düşman (Shieldbearer, Lancer), üç dalga, yumuşak hedefleme, Defiance sıralaması, basit kayıt ve animasyonlu bir Kael var. Model, klipler, efektler ve sesler geçicidir (G1 ve altı).

**Bu içeriği henüz hiç kimse oynamadı.** Bütün yeni sayılar ilk tahmindir.

## 2. Kabul kriterleri

| Kriter | Sonuç | Kanıt |
|---|---|---|
| Tüm cancel birleşimleri test edildi | BEKLİYOR | Birleşik kodda tam tur yapılacak |
| Simülatör sonsuz kombo bulmuyor | BEKLİYOR | İlk aramada 9 sonsuz döngü bulundu ve kapatıldı (§4). Düzeltilmiş kodda arama sürüyor |
| 5 kişiden 4'ü 15 dakikada en az 3 kombo buluyor | **Yapılmadı** | Senin yapman gerekiyor: [oyun testi kiti](docs/phases/phase_3/playtest_kit.md) |
| Frame verisi ve klipler bütün saldırılarda tutuyor | **Karşılandı** | 16 saldırıda süre eşit; vuruş yoluyla fark 0,00 cm, en çok 0,13 derece |

## 3. Testler

Birleşik kodda son tam tur: BEKLİYOR.

Parça parça geçenler: birim 323/323, animasyon 32/32, düşmanlar 72/72, dalgalar 10/10, Phase 3 kabul 37/37, juggle kuralı 8/8.

## 4. Birleştirirken bulunan ve düzeltilen kusurlar

1. **Dokuz sonsuz kombo.** Juggle ağırlığı, düşman tek tick ayakta durunca siliniyordu; düşman aynı anda yeniden fırlatılabiliyordu. Artık 30 kare kesintisiz serbest durması gerekiyor. Dokuzu da 60 ve 120 Hz'de en geç 385 karede kırılıyor (D-61).
2. Arenadan çıkan düşman saldırı sırasını elinde tutuyordu.
3. Her düşman gelişinde yeni bir uyarı görseli yaratılıyordu; artık dövüşten önce hazırlanıyor.
4. Takla klibinde sağ dirsek bir karede ters dönüyordu.
5. İki test, kodla ilgisiz sebeplerle ara sıra düşüyordu.

## 5. Performans

BEKLİYOR. Ölçüm, bilgisayarda bellek ve ekran kartı kullanan başka bir program açıkken geçerli olmaz.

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

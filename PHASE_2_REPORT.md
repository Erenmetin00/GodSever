# GODSEVER — Phase 2 Raporu: Temel Savaş Sistemi

Tarih: 2026-12-29 · Dal: `feature/phase-02` · Durum: **proje sahibinin onayını bekliyor**

## 1. Özet

Greatsword ile savaş oynanabilir: 4'lü hafif seri, ağır, launcher, dash saldırısı, hava serisi, guard, perfect parry, perfect dodge ve Riposte. Odada bir eğitim kuklası, saldıran bir kukla ve bir düşman (Levy) var.

Dört otomatik kabul kriteri karşılandı. **"Kuklaya vurmak iyi hissettiriyor" kriterini yalnızca sen değerlendirebilirsin.** Karakterler, efektler ve sesler geçicidir.

## 2. Kabul kriterleri

| Kriter | Sonuç | Kanıt |
|---|---|---|
| Tüm savunma ve saldırı sınıfı birleşimleri test edildi | **Karşılandı** | Birim ve kabul testleri |
| Pencereler frame'i frame'ine doğru | **Karşılandı** | Kabul testleri, 60 ve 120 Hz |
| Aynı kayıt 100/100 aynı olaylar | **Karşılandı** | 4 süreçte 100 aynı çalışma, 19'ar olay, aynı bilgisayar |
| Savaş `Visual` olmadan headless çalışıyor | **Karşılandı** | Görsel, dövüş öncesinde ve sırasında silindi |
| Kuklaya vurmak iyi hissettiriyor | **Senin kararın** | §7 |

## 3. Testler

Son tam çalıştırma: lint 282 script 0/0, frame verisi 16 saldırı 0/0, birim 228/228, entegrasyon 354/354, kabul 85/85, savaş kabulü 86/86, senaryolar 4 × 8/8. Runner öz testi 17/17.

Bundan sonra yalnızca benchmark kodu değişti; lint ve kabul grupları yeniden çalıştırıldı. Lint, kabul testlerinden önceki son küçük değişiklikten (sabit rastgelelik tohumu) sonra tekrarlanmadı.

## 4. Performans

Release, 1920×1080, V-Sync kapalı, RX 6700 XT, Ryzen 5 5500. 8 Levy, tüm efektler açık, 4 sn ısınma + 16 sn ölçüm, ayar başına bir ölçüm.

| | 60 Hz | 120 Hz |
|---|---|---|
| Savaş tick'i, ortalama / en kötü | 0,62 / 1,60 ms | 0,56 / 2,09 ms |
| Savaş tick'i sınırı | 5,5 ms | 2,75 ms |
| Motorun gösterdiği en yavaş fizik tick'i | **5,59 ms** | **4,29 ms** |
| Kare, p99 / en kötü | 2,32 / 7,04 ms | 5,78 / 23,35 ms |
| Olaydan kare sonuna, ortalama / en kötü | 9,1 / 19,0 ms | 5,5 / 10,6 ms |

Savaş kodu sınırların içinde. Motorun ölçtüğü tüm fizik adımının en yavaşı ise iki hızda da sınırı aşıyor; nedeni araştırılmadı. **Önerim 60 Hz'de kalmak** (O-08).

İlk kalabalık ölçümü geçersizdi: sürüm derlemesinde dövüş yüklenmemiş, araç bunu fark etmemişti. İkisi de düzeltildi; tablo düzeltmeden sonrasına ait.

## 5. Birleştirirken bulunan ve düzeltilen kusurlar

1. Launcher'dan sonra hemen vurunca Kael düşmanın altında asılı kalıyor, hava serisi boşa gidiyordu.
2. Levy her vuruşta beklemesini baştan başlatıyor, saldırgan oyuncuya neredeyse hiç vurmuyordu.
3. Basılı tutulan guard'dan dash ile çıkılamıyordu.
4. Efektler beyaz karakterin üzerinde okunmuyordu.

## 6. Bilinen eksikler

Tam liste: [KNOWN_ISSUES](docs/KNOWN_ISSUES.md). Phase 1'den yalnızca K-13 kapalı, diğerleri duruyor.

**Test edilmedi:** insan gözüyle savaş hissi, seslerin kulakla kontrolü, gerçek gamepad ve titreşim, perfect dodge'un görünüşü, renk körlüğü, başka bilgisayarlar.

**Açık:**
- Seri DPS'i 125,00 ölçüldü; tasarım tablosu 122 diyor, bandın üst sınırı 125.
- Havada sonsuz kombo mümkün; ağırlık sistemi Phase 3'te.
- Kilit ya da yön yokken saldırılar hedefe dönmüyor (Phase 3).
- Teknik mimari, QA belgesi ve README henüz Phase 2'ye göre güncellenmedi (K-27). Bu yüzden "belgeler güncel" şartı **tam karşılanmadı**.

## 7. Senin yapacakların

Oyunu başlat: `build\windows\godsever.exe`. Şunlara bak: vuruşların ağırlığı, tuşa tepki, parry ve dodge'un okunurluğu, sesler, Levy'nin zorluğu, launcher'dan sonra hava serisi. Launcher: hedefe kilitliyken geri + ağır saldırı.

## 8. Bekleyen kararlar

O-02 (yol haritası P1–P3), O-08 (60 Hz önerisi), O-11 (Salve), O-12 (inmeden önce zıplama) ve K-18 (DPS).

`main` birleştirmesi ve `phase-02` etiketi onayını bekliyor.

# GODSEVER — Phase 2 Raporu: Temel Savaş Sistemi

Tarih: 2026-12-29 · Dal: `feature/phase-02` · Durum: **proje sahibi onayladı (2026-12-29)**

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

Son tam çalıştırma (son kod, 36 saniye): lint 282 script 0/0, frame verisi 16 saldırı 0/0, birim 228/228, entegrasyon 355/355, kabul 85/85, savaş kabulü 86/86, senaryolar 4 × 8/8, belirlenimlilik 100/100. Runner öz testi 17/17 (daha önce; runner o zamandan beri değişmedi).

## 4. Performans

Release, 1920×1080, V-Sync kapalı, RX 6700 XT, Ryzen 5 5500. 8 Levy, tüm efektler açık, 4 sn ısınma + 20 sn ölçüm, ayar başına bir ölçüm (commit bde9f15).

| | 60 Hz | 120 Hz |
|---|---|---|
| Savaş tick'i, ortalama / en kötü | 0,51 / 1,81 ms | 0,45 / 1,18 ms |
| Yeni düşman yaratma, en kötü | 3,70 ms | 2,09 ms |
| Tüm fizik adımı, en yavaş | 5,01 ms | **2,93 ms** |
| Fizik adımı sınırı | 5,5 ms | 2,75 ms |
| Kare, p99 / en kötü | 1,81 / 5,90 ms | 1,87 / 3,94 ms |

Yazılım gecikmesi, olaydan kare sonuna (200 olay, önceki ölçüm): 60 Hz'de ortalama 9,1, en kötü 19,0 ms; 120 Hz'de 5,5 ve 10,6 ms.

60 Hz'de her şey sınırın içinde. En yavaş adımların nedeni dövüş ortasında sıfırdan düşman yaratmak; Phase 3'te düşmanlar önceden hazırlanmalı (K-26). 120 Hz bu yüzden sınırı biraz aşıyor. **Önerim 60 Hz'de kalmak** (O-08).

**Düzeltme:** Bu raporun ilk sürümündeki sayılar geçersizdi. Ölçüm aracı, sildiği bir düşmanı kullanmayı sürdürüyordu; program 15 denemenin 7'sinde çöktü. Oyunun kendisi bu düşmanı hiç silmiyor. Hata düzeltildi, testi yazıldı ve ardından 20 denemenin 20'si sorunsuz bitti (K-28).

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

## 7. Senin yapacakların

Oyunu başlat: `build\windows\godsever.exe`. Şunlara bak: vuruşların ağırlığı, tuşa tepki, parry ve dodge'un okunurluğu, sesler, Levy'nin zorluğu, launcher'dan sonra hava serisi. Launcher: hedefe kilitliyken geri + ağır saldırı.

## 8. Bekleyen kararlar

O-02 (yol haritası P1–P3), O-08 (60 Hz önerisi), O-11 (Salve), O-12 (inmeden önce zıplama) ve K-18 (DPS).

**Sonuç (2026-12-29):** Phase 2 onaylandı. O-02 kabul edildi, 60 Hz kaldı, O-11 ve O-12 uygulandı, K-18 giderildi (formül her vuruşta bir frame fazla sayıyordu; doğru değer 125). Ayrıntılar: D-43 ile D-48.

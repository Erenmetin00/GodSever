# GODSEVER — Phase 1 Raporu: Hareket ve Kamera

Tarih: 2026-12-29 · Dal: `feature/phase-01` · Durum: **proje sahibinin onayını bekliyor**

## 1. Özet

Gri bir test odasında koşma, sprint, dash, zıplama, çift zıplama, üçüncü şahıs kamera ve hedef kilidi çalışıyor. Klavye/fare ve gamepad aynı input sisteminden geçiyor.

Dokuz kabul kriterinden **altısı karşılandı, ikisi kısmen karşılandı, biri yalnızca sende**:

- **Kısmen:** Gamepad yalnızca simüle edilmiş olaylarla denendi. Gecikmenin yalnızca yazılım kısmı ölçüldü.
- **Sende:** "Beş dakika sadece dolaşmak keyifli mi?" sorusunu test cevaplayamaz.

Savaş, düşman, animasyon ve ses yok; bunlar sonraki fazların işi. Karakter ve oda G0 seviyesinde yer tutucudur, bitmiş görsel değildir.

## 2. Kabul kriterleri

| # | Kriter | Sonuç | Kanıt |
|---|---|---|---|
| 1 | Hareket değerleri tasarımın ±%2'si içinde | **Karşılandı**, zaman pencereleri için bir notla (§3) | 60 ve 120 Hz testleri |
| 2 | Input'a en fazla 1 tick'te tepki | **Karşılandı**, bir bilinçli istisnayla (§3) | 5 ölçümde 300'er olay: hepsi 1 tick |
| 3 | Kamera 20 noktalı parkurda duvara girmiyor | **Karşılandı** | 31.941 konumda 0 ihlal (16:9, FOV 90) |
| 4 | Testler tek headless komutla geçiyor | **Karşılandı** | `pwsh tools/run_tests.ps1`: 308/308 |
| 5 | Boş arena release build'de 1080p'de 60 FPS | **Karşılandı** | Ortalama 1,25 ms, en kötü 2,42 ms (sınır 16,7 ms) |
| 6 | Gecikme ölçümü, 60/120 Hz, D3D12/Vulkan kararı | **Kısmen** | Yazılım ölçüldü, kararlar verildi. Tıklamadan ekrana süre ölçülmedi |
| 7 | Blender test figürünün boyu, yönü, animasyonu doğru | **Karşılandı** | 6 test: 1,85 m, +Z yönü, 1,0 sn'lik klip |
| 8 | Klavye/fare ve gamepad tam çalışıyor | **Kısmen** | Tüm atamalar olaylarla test edildi; **gerçek gamepad denenmedi** |
| 9 | Beş dakika dolaşmak keyifli | **Senin kararın** | §8'deki liste |

## 3. Ölçülen hareket değerleri

| Değer | Tasarım | 60 Hz | 120 Hz |
|---|---|---|---|
| Yer dash'i | 4,5 m / 20f | tam | tam |
| Hava dash'i | 4,0 m / 18f | tam | tam |
| Zıplama yüksekliği | 2,4 m | 2,390 m | 2,391 m |
| Tepeye ulaşma | 0,36 sn | 0,3667 sn (+%1,85) | 0,3583 sn |
| Çift zıplama | 1,8 m | 1,7995 m | 1,7998 m |

Koşma, sprint, hızlanma ve dönüş hızı da testlerde tasarımla eşleşiyor.

**Zaman pencereleri:** Coyote, zıplama tamponu, dash süresi ve dash'ten çıkış bağımsız kabul testlerinde ±1 tick toleransla ölçülüyor. Kısa sürelerde 1 tick, %2'den fazladır (6f'de yaklaşık %17). Daha ince ölçüm 60 Hz'de mümkün değil.

**1 tick istisnası:** Gamepad'de kilit (R3), L3 + R3 ile çakışmasın diye tuş bırakılınca ya da en geç 6 frame sonra devreye giriyor. Klavye/farede bekleme yok.

## 4. Performans ve gecikme

Release build, 1920×1080, V-Sync kapalı, RX 6700 XT, 240 Hz ekran. Boş arena ve test odası için 10 sn ısınma + 60 sn ölçüm; karşılaştırmalar için 5 + 20 sn.

| Sahne | Ortalama | p99 | En kötü |
|---|---|---|---|
| Boş arena, D3D12 | 1,25 ms | 1,40 ms | 2,42 ms |
| Test odası, D3D12 | 0,88 ms | 1,20 ms | 2,52 ms |
| Test odası, D3D12 (kısa) | 0,88 ms | 1,19 ms | 2,10 ms |
| Test odası, Vulkan (kısa) | 0,98 ms | 1,34 ms | 2,74 ms |
| Test odası, D3D12, 120 Hz (kısa) | 0,89 ms | 1,19 ms | 3,49 ms |

Hiçbir ölçümde 16,7 ms aşılmadı ve oynarken shader derlenmedi. Boş arena odadan yavaş, çünkü SSAO, glow ve gökyüzü açık. **Bu sayılar oyunun hızını göstermez:** savaş, efekt ve gerçek görseller henüz yok.

Yazılım gecikmesi, olaydan karenin sonuna kadar (300 olay):

| Ayar | Ortalama | p95 | En kötü |
|---|---|---|---|
| 60 Hz, V-Sync açık | 12,3 ms | 20,3 ms | 24,4 ms |
| 120 Hz, V-Sync açık | 8,4 ms | 13,6 ms | 16,8 ms |
| 60 Hz, V-Sync kapalı | 9,4 ms | 17,1 ms | 18,8 ms |
| 120 Hz, V-Sync kapalı | 5,3 ms | 9,3 ms | 9,9 ms |
| 60 Hz, V-Sync açık, Vulkan | 13,0 ms | 21,6 ms | 25,0 ms |

Fare/USB, Windows, GPU, ekran ve interpolasyonun eklediği en fazla 1 tick bu sayılara dahil değil. 85 ms'lik tıklamadan ekrana hedefi bu yüzden **doğrulanmadı**; yüksek hızlı kamera gerekir.

**Verilen kararlar:**

- **D3D12 varsayılan kaldı** (D-30). Fark küçük ama iki ölçütte de D3D12 önde. Her karşılaştırma bir kez, tek bir ekran kartında yapıldı.
- **Şimdilik 60 Hz** (D-31). 120 Hz ortalama 4 ms kazandırıyor, ama tick başına işlemci süresini yarıya indiriyor. Son karar savaş sistemi varken, Phase 2'de.

## 5. Testler

| Grup | Sonuç |
|---|---|
| Lint | 100 script, 0 hata, 0 uyarı |
| Birim | 84/84 |
| Entegrasyon | 140/140 |
| Kabul (bağımsız yazıldı) | 84/84 |
| Runner öz testi | 8/8 |

Hepsi yaklaşık 20 saniye sürüyor. Öz test önemli: GUT, bozuk bir test dosyasında da "başarılı" kodu döndürüyor; runner bunu ve sonsuz döngüyü yakalıyor.

Runner, Jolt'un tek bir uyarısını ("maximum number of jobs") bilerek yok sayıyor. Uyarı yalnızca hızlandırılmış testlerde görüldü ve testleri rastgele düşürüyordu.

## 6. Çalışma şekli

| Alan | Yapan | Sahip olduğu yerler |
|---|---|---|
| Mimari, sözleşmeler, entegrasyon, ölçüm, rapor | Ana agent | `src/core`, `src/world`, `data`, belgeler, proje ayarları |
| Hareket | Subagent 1 | `player.gd`, `motor.gd`, `states/` |
| Kamera ve hedefleme | Subagent 2 | `src/camera`, `scenes/camera` |
| Input | Subagent 3 | `src/actors/player/input` |
| Test otomasyonu, debug araçları | Subagent 4 | `tools`, `src/debug`, `tests/acceptance`, `tests/performance` |

Her subagent ayrı bir git worktree'de çalıştı. Dört dalda da sahiplik ihlali çıkmadı ve birleştirmeler çakışmasız oldu. İlk üç dalın testlerini birleştirmeden önce kendim tekrar çalıştırdım; dördüncünün öz testini kendi dalında, kabul testlerini birleşik kodda çalıştırdım.

**Birleştirirken bulunan ve düzeltilen kusurlar:**

1. Oyun hızı ayarı oyuncuyu yavaşlatmıyordu. Hata ana agent'ın yazdığı saatteydi.
2. Kamera basamakta tek karede 23 cm sıçrıyordu; artık yumuşatılıyor.
3. Gamepad'de LT'yi tutmak, tampona gereksiz bir "basış" yazıyordu.
4. Headless export shader'ları **uyarı vermeden** pakete koymuyordu. `tools/export_release.ps1` artık bunu kontrol ediyor.

## 7. Bilinen eksikler

**Yapılmadı:**

- Combat Design §12'deki "havada savaşırken kamera, yerdeki gölge görünecek kadar açılsın" kuralı yok. Hava savaşıyla birlikte Phase 3'e öneriyorum.
- Tuş atama sistemi çalışıyor, ama ayar ekranı yok (Phase 13).

**Test edilmedi:**

- Gerçek gamepad; elle kullanılan fare ve Türkçe klavye
- Oyun penceresinden çıkıp dönme (alt-tab), gerçek pencerede
- Hareketli platformlar, karmaşık çarpışma geometrisi, 16:9'dan geniş ekranlar
- Başka bilgisayarlar ve ekran kartları

**Dikkat edilecekler:**

- Kilitliyken karakter, tam önündeki hedefin alt kısmını örtüyor. Savaşta rahatsız ederse kamera yana kaydırılmalı.
- Kamera ince bir direğin önünden geçerken en fazla 0,99 m atlayabiliyor.
- Kameradaki birkaç geçici sabit henüz veri dosyasında değil.
- Bir testte izlenen nesneyi yarıda silmek bazen çalışmayı kilitledi. Nedeni kanıtlanmadı; runner böyle bir durumu süre sınırıyla durduruyor.
- **Depo yalnızca bu bilgisayarda.** Uzak kopya yok, disk bozulursa her şey gider.

**Phase 0 raporuna düzeltme:** Orada Blender'ın kurulu olduğu yazıyordu; bunu yalnızca Windows kayıtlarına dayandırmıştım. Program dosyaları aslında `D:\C Diskinden Tasinanlar\Masaustu\ECHOLALIA\Blender Foundation\Blender 5.3\` altında. Blender oradan çalışıyor, o klasörü silme.

## 8. Senin yapacakların

Oyunu başlat: `build\windows\godsever.exe`

| Eylem | Klavye/fare | Gamepad |
|---|---|---|
| Hareket / kamera | WASD / fare | Sol / sağ çubuk |
| Dash, basılı tutunca sprint | Shift | B |
| Zıplama (havada ikinci kez) | Space | A |
| Hedef kilidi | Tab | R3 |

Beş dakika dolaş ve şunlara bak:

1. Karakter hemen tepki veriyor mu, yoksa ağır mı?
2. Zıplama ve dash uzunluğu doğru geliyor mu?
3. Kamera rahatsız ediyor mu, mide bulandırıyor mu?
4. Kilitliyken hedef rahat görünüyor mu?
5. Varsa gamepad ile de dene.

Bütün hız ve mesafeler `data/player/movement_config.tres` ve `data/camera/camera_config.tres` içinde; kod değişmeden ayarlanabilir. Değer değişirse ilgili testler ve tasarım belgesi de güncellenmeli.

## 9. Phase 2'den önce gereken kararlar

| Konu | Önerim |
|---|---|
| Phase 1 onayı | Oynadıktan sonra |
| O-02: Yol haritası değişiklikleri P1–P3 | Üçünü de kabul et |
| O-11: Salve'nin tampon süresi ve önceliği tasarımda yok | Hareket ailesi, 8f, zıplamadan düşük öncelik |
| O-12: Yere inmeden hemen önce zıplamaya basınca çift zıplama harcanıyor | Oynayarak karar ver |

Ayrıntılar: [karar günlüğü](docs/DECISION_LOG.md), [Phase 1 planı](docs/phases/PHASE_1_PLAN.md), [çalıştırma komutları](AGENTS.md).

`main` dalı ve `phase-01` etiketi onayını bekliyor.

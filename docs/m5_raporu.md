# Modül M5 Raporu — Analitik ve Raporlama (S7: Otel ve Pansiyon Rezervasyonu)

**Ders:** YZG3003 Veritabanı Yönetim Sistemleri (Güz 2026–2027)  
**Senaryo:** S7 — Otel ve Pansiyon Rezervasyonu  
**VTYS:** PostgreSQL 18.4  
**Tarih:** 2026-12-30  

---

## 1. Giriş ve Amaç

İşlemsel (OLTP) veritabanı (`public` şeması) rezervasyon çakışmalarını engellemek, 72 saat iptal cezasını tutarlı hesaplamak ve fatura/ödeme bütünlüğünü BCNF düzeyinde korumak üzere tasarlanmıştır. Ancak yönetim kararları için gereken mevsimsel doluluk, il bazlı alt toplamlar, misafir kohort tutma oranları ve yıl-üzeri-yıl (YoY) gelir karşılaştırmaları gibi analitik (OLAP) sorgular, 17 normalize tablo üzerinde çok sayıda birleştirme (`JOIN`) ve tekrarlayan hesaplama gerektirir.

Bu modülde, işlemsel şemadan türetilen bir **yıldız şema (`dw`)**, PostgreSQL 18.4 **`MERGE`** komutuyla çalışan **artımlı (incremental) ETL prosedürü**, **8 analitik rapor** ve kilitlemesiz (`CONCURRENTLY`) yenilenen **somutlaştırılmış görünüm paneli** geliştirilmiş ve gerçek veriler üzerinde ölçülmüştür (`sql/V6__m5_yildiz_sema.sql`, `modul/m5_analitik/`).

---

## 2. Yıldız Şema Tasarımı (`dw` Şeması)

### 2.1 Tane Düzeyi (Grain) ve Olgu Tablosu
Olgu tablosu **`dw.f_konaklama_geliri`** için tane düzeyi **tek bir oda rezervasyon satırı (`rezervasyon_odasi_id`)** olarak belirlenmiştir (Karar Günlüğü `KG-13`).

| Sütun Grubu | Sütunlar | Açıklama |
| :--- | :--- | :--- |
| **Anahtarlar** | `rezervasyon_odasi_id` (PK), `rezervasyon_id` | OLTP izlenebilirliği ve artımlı `MERGE` eşleşme anahtarı |
| **Boyut FK'leri** | `tarih_id`, `(tesis_id, oda_no)`, `misafir_id`, `sezon_id` | 4 boyuta doğrudan tek atlamalı (1-hop) birleştirme |
| **Dejenere / Durum** | `rezervasyon_durumu`, `oda_durumu` | Aktif / iptal filtrelemesi (`FILTER WHERE`) |
| **Ölçütler (Facts)** | `gece_sayisi`, `yetiskin_sayisi`, `cocuk_0_6_sayisi`, `cocuk_7_12_sayisi`, `toplam_kisi`, `konaklama_tutari`, `hizmet_payi`, `ceza_tutari`, `toplam_gelir` | Toplanabilir (additive) sayısal ölçütler (`numeric(12,2)`) |

### 2.2 Boyut Tabloları (4 Boyut)
1. **`dw.d_tarih` (1.095 satır):** `2025-01-01` – `2027-12-31` aralığında her takvim günü için `tarih_id` (`YYYYMMDD`), `yil`, `ceyrek`, `ay`, `ay_adi`, `hafta`, `hafta_sonu_mu` ve `mevsim` nitelikleri.
2. **`dw.d_tesis_oda` (180 satır):** `tesis`, `oda_tipi` ve `oda` tabloları tek bir boyutta birleştirilmiştir (bilinçli denormalizasyon). Böylece il, tesis türü, yıldız sayısı, oda tipi ve kapasite bazlı kırılımlarda yalnızca tek bir `JOIN` yeterlidir.
3. **`dw.d_misafir` (150 satır):** EER üst/alt tip yapısı (`misafir` + `bireysel_misafir` + `acente`) tek boyut tablosuna indirgenmiş, kohort analizini hızlandırmak için `ilk_giris_ayi` niteliği ön-hesaplanmıştır.
4. **`dw.d_sezon` (120 satır):** Tesislerin sezon tanımları ve geçerlilik aralıkları.

**İlk Yükleme Sonrası Satır Sayıları (PostgreSQL 18.4):**
`d_tarih = 1.095`, `d_tesis_oda = 180`, `d_misafir = 150`, `d_sezon = 120`, `f_konaklama_geliri = 1.150`, `mv_aylik_il_ozet = 269`.

### 2.3 Yıldız Şema İlişki Diyagramı

```text
                    +---------------------+
                    |     dw.d_tarih      |
                    | (PK: tarih_id)      |
                    +----------+----------+
                               | 1:N
+---------------------+        |        +---------------------+
|   dw.d_tesis_oda    | 1:N    v    N:1 |     dw.d_sezon      |
| (PK: tesis_id,      +---> [dw.f_konaklama_geliri] <---+ (PK: sezon_id)      |
|      oda_no)        | (PK: rezervasyon_odasi_id)      |                     |
+---------------------+        ^        +---------------------+
                               | N:1
                    +----------+----------+
                    |    dw.d_misafir     |
                    | (PK: misafir_id)    |
                    +---------------------+
```

---

## 3. Artımlı Yükleme (`MERGE`) ve Canlı Doğrulama

`dw.sp_m5_artimli_yukle()` prosedürü her boyut ve olgu tablosu için PostgreSQL 18.4 **`MERGE INTO`** komutunu kullanır:
* **`WHEN NOT MATCHED`:** Yalnızca OLTP'ye yeni eklenen kayıtları olgu/boyut tablolarına yazar.
* **`WHEN MATCHED AND (... IS DISTINCT FROM ...)`:** Yalnızca durumu (ör. `ONAYLI → IPTAL`) veya toplam geliri değişen satırları günceller; değişmeyen satırlara gereksiz disk yazımı yapmaz.

`modul/m5_analitik/01_artimli_merge_testi.sql` senaryosunun PostgreSQL 18.4 çıktısı:

| Aşama | İşlem | `f_konaklama_geliri` Satır Sayısı | `M5-ETL-TEST-01` Durumu | `konaklama_tutari` | `ceza_tutari` | `toplam_gelir` |
| :-: | :--- | :-: | :--- | --: | --: | --: |
| 0 | Başlangıç durumu | 1.150 | *(yok)* | — | — | — |
| 1 | Yeni OLTP rezervasyon + `CALL dw.sp_m5_artimli_yukle()` | **1.151** | `AKTIF` (`rezervasyon_odasi_id=1165`) | 12.262,50 | 0,00 | 12.262,50 |
| 2 | ≤72 saat geç iptal + `CALL dw.sp_m5_artimli_yukle()` | **1.151** *(tekrar yok)* | `IPTAL` (`rezervasyon_odasi_id=1165`) | 0,00 | 4.087,50 | 4.087,50 |

Test, artımlı `MERGE` yüklemesinin hem yeni eklemede hem de durum/ceza güncellemesinde idempotent ve kayıpsız çalıştığını doğrulamaktadır.

---

## 4. Sekiz Analitik Rapor ve Bulgular (`modul/m5_analitik/02_analitik_raporlar.sql`)

Tüm raporlar `proje_s7` üzerinde PostgreSQL 18.4 ile çalıştırılmış, ham çıktılar `modul/m5_analitik/sonuclar/analitik_raporlar.txt` dosyasına kaydedilmiştir.

### R1 — `ROLLUP` (Yıl → İl → Tesis Türü Hiyerarşik Alt Toplamları)
`GROUP BY ROLLUP (dt.yil, dto.il, dto.tesis_turu)` ile hem detay kırılım hem il ve yıl alt toplamları tek geçişte üretilmiştir.
* **Öne çıkan bulgu:** 2025 yılında en yüksek ciroyu **Muğla (1.889.189,60 TL / 237 oda-gece)** ve **Nevşehir (1.531.662,65 TL / 182 oda-gece)** üretmiştir; Muğla gelirinin %63,6'sı otellerden (`1.201.117,55 TL`), %36,4'ü pansiyonlardan (`688.072,05 TL`) gelmektedir.

### R2 — `GROUPING SETS` (Mevsim × Oda Tipi × Misafir Türü Gelir Küpü)
`(mevsim, oda_tipi)`, `(oda_tipi, misafir_turu)`, `(mevsim)` ve genel toplam `()` tek sorguda hesaplanmıştır.
* **Öne çıkan bulgu:** Yaz sezonu tek başına **13.011.089,98 TL** (462 aktif konaklama) ile İlkbahar (`5.040.573,88 TL`) ve Sonbahar (`5.038.638,25 TL`) sezonlarının 2,58 katına ulaşmaktadır. Yaz aylarında **Suit Oda** yalnızca 111 konaklama ile `4.892.347,00 TL` (ort. `44.075,20 TL`) getirerek en kârlı segmenttir.

### R3 — 3 Aylık Hareketli Ortalama (`AVG() OVER`)
`ROWS BETWEEN 2 PRECEDING AND CURRENT ROW` penceresiyle aylık mevsimsel dalgalanmalar yumuşatılmıştır.
* **Öne çıkan bulgu:** 2025 Ocak'ta `239.835,00 TL` olan aylık gelir, Mayıs–Ağustos bandında `1,55–1,74 M TL` düzeyine çıkmış; 3 aylık hareketli ortalama **Temmuz 2025'te `1.676.589,34 TL`** ile zirve yaptıktan sonra Aralık 2025'te `461.305,02 TL`'ye gerilemiştir.

### R4 — Yüzdelikler (`PERCENTILE_CONT` P50/P75/P90 ve `NTILE(4)`)
| Oda Tipi | Adet (n) | Ortalama (TL) | Medyan P50 (TL) | P75 (TL) | P90 (TL) |
| :--- | --: | --: | --: | --: | --: |
| Suit Oda | 287 | 36.867,43 | 32.170,00 | 46.972,90 | 67.987,08 |
| Aile Odası | 368 | 24.323,56 | 21.359,80 | 30.791,70 | 41.988,72 |
| Standart Oda | 370 | 16.809,34 | 14.609,25 | 21.148,13 | 29.979,65 |

* **Yorum:** Tüm oda tiplerinde ortalama > medyan (`P50`) olması dağılımın sağa çarpık (uzun konaklamalı yüksek tutarlı rezervasyonların ortalamayı yukarı çektiğini) göstermektedir. `NTILE(4)` sınıflandırmasında **1. çeyreklik (en yüksek gelir dilimi)** tesisler: *Kapadokya Kaya Suit* (`1.742.420,25 TL`), *Cunda Zeytin Butik*, *Urla Bağ Pansiyon*, *Alaçatı Taş Konak* ve *Göreme Vadi Butik* olmuştur.

### R5 — Çeyreklik Misafir Kohort ve Tutma (Retention) Analizi
Her misafirin ilk aktif konaklama çeyreği (`kohort_ceyrek`) baz alınarak sonraki çeyreklerde (`ceyrek_farki = 0..4`) tekrar gelen misafir yüzdesi hesaplanmıştır:

| Kohort | Q+0 (Boyut) | Q+1 Tutma | Q+2 Tutma | Q+3 Tutma | Q+4 Tutma |
| :--- | --: | --: | --: | --: | --: |
| **2025-Q1** | 55 (%100,0) | 40 (%72,7) | 41 (%74,5) | 27 (%49,1) | 18 (%32,7) |
| **2025-Q2** | 58 (%100,0) | 46 (%79,3) | 24 (%41,4) | 20 (%34,5) | 35 (%60,3) |
| **2025-Q3** | 19 (%100,0) | 5 (%26,3) | 5 (%26,3) | 13 (%68,4) | 16 (%84,2) |

* **Yorum:** 2025-Q2 ve 2025-Q3 kohortları kış çeyreklerinde düşüş gösterdikten sonra bir sonraki yılın yaz dönemine denk gelen Q+3/Q+4'te **%60,3 – %84,2** oranıyla güçlü biçimde geri dönmektedir (mevsimsel tekrar ziyaret örüntüsü).

### R6 — Dönem Karşılaştırması (`LAG` — 2025 vs 2026 Aynı Ay YoY)
`LAG(toplam_gelir) OVER (PARTITION BY ay ORDER BY yil)` ile 2026 ayları 2025'in aynı aylarıyla karşılaştırılmıştır:

| Ay (2026) | Oda-Gece | 2026 Gelir (TL) | 2025 Gelir (TL) | YoY Büyüme (%) |
| :--- | --: | --: | --: | --: |
| Ocak | 60 | 292.694,70 | 239.835,00 | +%22,04 |
| Şubat | 70 | 450.832,75 | 283.358,00 | +%59,10 |
| Mart | 56 | 344.218,35 | 379.949,00 | -%9,40 |
| Nisan | 99 | 599.271,30 | 764.188,00 | -%21,58 |
| Mayıs | 125 | 1.209.072,40 | 1.743.874,83 | -%30,67 |
| Haziran | 257 | 2.418.098,60 | 1.729.977,79 | +%39,78 |
| Temmuz | 351 | 3.199.632,70 | 1.555.915,39 | **+%105,64** |
| Ağustos | 265 | 2.364.539,00 | 1.742.926,50 | +%35,66 |
| Eylül | 150 | 1.431.360,60 | 1.368.590,75 | +%4,59 |
| Ekim | 111 | 767.163,25 | 446.695,50 | +%71,74 |
| Kasım | 89 | 573.444,75 | 451.383,40 | +%27,04 |
| Aralık | 118 | 908.619,27 | 485.836,15 | +%87,02 |

* **Yorum:** Yaz ve kış aylarında güçlü büyüme yakalanırken Mart–Mayıs bahar geçişinde daralma gözlenmiştir; bu dönem için erken rezervasyon kampanyası önerilir.

### R7 — Grup İçi İlk N (`ROW_NUMBER` — Her Mevsimde İlk 3 Tesis)
| Mevsim | 1. Tesis (Gelir) | 2. Tesis (Gelir) | 3. Tesis (Gelir) |
| :--- | :--- | :--- | :--- |
| **Yaz** | Göreme Vadi Butik (997.371,15) | Urla Bağ Pansiyon (994.557,09) | Cunda Zeytin Butik (919.810,95) |
| **İlkbahar** | Kapadokya Kaya Suit (620.226,00) | Uludağ Zirve Otel (435.256,75) | Alaçatı Taş Konak (377.773,35) |
| **Sonbahar** | Urla Bağ Pansiyon (417.922,35) | Karadeniz İncisi Otel (327.527,60) | Uzungöl Sedir Pansiyon (324.754,50) |
| **Kış** | Alaçatı Taş Konak (255.902,90) | Ölüdeniz Panorama Otel (207.577,30) | Marmaris Liman Pansiyon (199.963,80) |

### R8 — İptal, 72 Saat Ceza Analizi ve Somutlaştırılmış Görünüm Paneli
| Misafir Türü | Tesis Türü | Toplam Kayıt | İptal Sayısı | İptal Oranı (%) | Ceza Geliri (TL) | Net Gelir (TL) |
| :--- | :--- | --: | --: | --: | --: | --: |
| ACENTE | OTEL | 54 | 7 | %12,96 | 18.754,20 | 1.211.433,74 |
| ACENTE | PANSIYON | 48 | 6 | %12,50 | 0,00 | 1.012.958,95 |
| ACENTE | BUTIK | 48 | 6 | %12,50 | 4.633,20 | 1.221.418,05 |
| BIREYSEL | OTEL | 400 | 50 | %12,50 | 148.927,95 | 8.805.986,93 |
| BIREYSEL | BUTIK | 321 | 32 | %9,97 | 82.412,70 | 7.730.946,57 |
| BIREYSEL | PANSIYON | 279 | 24 | %8,60 | 83.074,35 | 6.106.536,14 |

* **Panel sorgusu (`dw.mv_aylik_il_ozet`):** 2026 yılının gelir lideri illeri tek taramada anlık olarak **İzmir (`2.052.202,55 TL`)**, **Muğla (`1.863.189,60 TL`)** ve **Nevşehir (`1.853.969,65 TL`)** olarak okunmaktadır.

---

## 5. Rapor Paneli ve Somutlaştırılmış Görünüm Yenileme Stratejisi

Rapor paneli iki somutlaştırılmış görünümle desteklenir:
1. **`dw.mv_aylik_il_ozet`** (benzersiz indeks: `uq_dw_mv_aylik_il_ozet (yil, ay, il)`)
2. **`public.mv_tesis_aylik_doluluk`** (benzersiz indeks: `uq_mv_tesis_aylik_doluluk (tesis_id, ay)`)

**Yenileme Mimarisi (`dw.sp_m5_panel_yenile()`):**
* **Yöntem:** Önce `dw.sp_m5_artimli_yukle()` ile yalnızca değişen OLTP kayıtları `MERGE` edilerek yıldız şemaya aktarılır; ardından her iki somutlaştırılmış görünüm **`REFRESH MATERIALIZED VIEW CONCURRENTLY`** ile yenilenir.
* **Neden `CONCURRENTLY`?** Standart `REFRESH` işlem süresince `ACCESS EXCLUSIVE` kilidi alarak rapor paneli okuyucularını bloklar. Benzersiz indeks sayesinde `CONCURRENTLY` yalnızca farkları uygular ve okuma sorgularını kesintiye uğratmaz.
* **Zamanlama:** Gerçek üretim ortamında saatlik veya gece 02:00 `pg_cron` göreviyle çalıştırılması önerilir; küçük veri hacminde (`1.150` olgu satırı) tam panel yenilemesi milisaniyeler içinde tamamlanmaktadır.

---

## 6. İşlemsel (OLTP) ve Analitik (OLAP) Şema Farkı ile Denormalizasyon Tartışması

| Kriter | İşlemsel Şema (`public` — OLTP) | Analitik Şema (`dw` — OLAP) |
| :--- | :--- | :--- |
| **Normal Form** | BCNF / 3NF (17 tablo, sıfır tekrar) | Bilinçli denormalize Yıldız Şema (1 olgu + 4 boyut) |
| **İş Yükü** | Çok sayıda kısa `INSERT`/`UPDATE` + eşzamanlı kilit (`M2`) | Az sayıda geniş taramalı `SELECT`, `GROUP BY`, pencere |
| **Bütünlük** | `EXCLUDE`, `CHECK`, FK ve tetikleyicilerle anlık koruma | Yalnızca kontrollü ETL (`MERGE`) üzerinden yazma |
| **Birleştirme Derinliği** | Tesis + oda + misafir + fatura için 5–7 `JOIN` | En fazla 1–4 yıldız `JOIN` (tek atlama) |

**Denormalizasyon Burada Neden Kabul Edilir?**
OLTP tarafında `tesis_adi` veya `oda_tipi_adi` bilgisini `oda` tablosunda tekrarlamak güncelleme anomalisi doğurur. Ancak `dw` şemasına son kullanıcı doğrudan yazmaz; tüm yazmalar tek kapıdan (`dw.sp_m5_artimli_yukle()`) kontrollü biçimde yapılır. Dolayısıyla `dw.d_tesis_oda` ve `dw.d_misafir` tablolarındaki kontrollü denormalizasyon veri tutarsızlığı riski yaratmadan birleştirme sayısını yarıya indirir, rapor sorgularını sadeleştirir ve analitik okuma performansını belirgin biçimde artırır.

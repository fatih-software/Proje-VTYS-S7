# Ç7 — Sorgu Seti, İlk 10 Satır Çıktıları ve ER Yolları (S7)

**Veritabanı:** PostgreSQL 18.4 (`proje_s7` — `kur.sql` ile temiz kurulum sonrası gerçek çıktılar)  
**Toplam Sorgu Sayısı:** 16 (Yönerge alt sınırı: 15; tüm kapsama kalemleri eksiksiz)

## Kapsama Özeti

| Kapsama Kalemi | İstenen | Karşılayan Sorgular |
| :--- | :-: | :--- |
| 3+ tablolu birleştirme | ×3 | Q01, Q02, Q03 |
| Dış birleştirme (`LEFT JOIN`) / anti-join (`NOT EXISTS`) | ×2 | Q04 (`NOT EXISTS`), Q05 (`LEFT JOIN`) |
| `GROUP BY + HAVING` | ×2 | Q06, Q07 |
| İlişkili alt sorgu | ×1 | Q08 |
| Küme işlemi (`INTERSECT`) | ×1 | Q09 |
| İlişkisel bölme ("… hepsini alan") | ×1 | Q10 |
| `WITH RECURSIVE` (öz-ilişki üzerinde) | ×1 | Q11 |
| Pencere fonksiyonları (sıralama, `LAG`, birikimli toplam) | ×3 | Q12 (`DENSE_RANK`), Q13 (`LAG`), Q14 (`SUM() OVER`) |
| `MERGE` (upsert) | ×1 | Q15 |
| `JSONB` sorgusu | ×1 | Q16 |

---

## Q01: 3+ Tablo Birleştirme (1/3)

- **Dosya:** `sorgular/Q01_tesis_oda_tipi_gelir.sql`
- **İş Sorusu:** Her tesis ve oda tipi bazında aktif (iptal edilmemiş) rezervasyon sayısı, toplam satılan oda-gece ve toplam konaklama geliri nedir?
- **ER Yolu:** `tesis --(1:N)--> oda_tipi --(1:N)--> oda --(1:N)--> rezervasyon_odasi --(N:1)--> rezervasyon`

```sql
-- Q01: 3+ Tablo Birleştirme (1/3)
-- İş sorusu: Her tesis ve oda tipi bazında aktif (iptal edilmemiş) rezervasyon sayısı,
--            toplam satılan oda-gece ve toplam konaklama geliri nedir?
-- ER yolu: tesis --(1:N)--> oda_tipi --(1:N)--> oda --(1:N)--> rezervasyon_odasi --(N:1)--> rezervasyon

SELECT
    t.ad AS tesis_adi,
    t.il,
    ot.ad AS oda_tipi,
    COUNT(DISTINCT r.rezervasyon_id) AS aktif_rezervasyon_sayisi,
    SUM(ro.cikis_tarihi - ro.giris_tarihi) AS toplam_oda_gece,
    SUM(ro.konaklama_tutari) AS toplam_konaklama_geliri
FROM tesis t
JOIN oda_tipi ot ON ot.tesis_id = t.tesis_id
JOIN oda o ON o.tesis_id = ot.tesis_id AND o.oda_tipi_id = ot.oda_tipi_id
JOIN rezervasyon_odasi ro ON ro.tesis_id = o.tesis_id AND ro.oda_no = o.oda_no
JOIN rezervasyon r ON r.rezervasyon_id = ro.rezervasyon_id
WHERE r.durum <> 'IPTAL'
  AND ro.durum = 'AKTIF'
GROUP BY t.tesis_id, t.ad, t.il, ot.oda_tipi_id, ot.ad
ORDER BY toplam_konaklama_geliri DESC
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
tesis_adi         |    il     |  oda_tipi  | aktif_rezervasyon_sayisi | toplam_oda_gece | toplam_konaklama_geliri 
--------------------------+-----------+------------+--------------------------+-----------------+-------------------------
 Kapadokya Kaya Suit      | Nevşehir  | Suit Oda   |                       18 |              60 |               815287.50
 Göreme Vadi Butik        | Nevşehir  | Suit Oda   |                       19 |              62 |               801964.80
 Urla Bağ Pansiyon        | İzmir     | Suit Oda   |                       25 |              64 |               683266.50
 Cunda Zeytin Butik       | Balıkesir | Suit Oda   |                       17 |              60 |               649806.30
 Alaçatı Taş Konak        | İzmir     | Aile Odası |                       21 |              81 |               640926.00
 Sapanca Doğa Resort      | Sakarya   | Suit Oda   |                       15 |              44 |               638223.30
 Bozcaada Rüzgar Pansiyon | Çanakkale | Suit Oda   |                       20 |              62 |               636669.00
 Alaçatı Taş Konak        | İzmir     | Suit Oda   |                       17 |              54 |               630431.10
 Cunda Zeytin Butik       | Balıkesir | Aile Odası |                       27 |              80 |               587152.80
 Ölüdeniz Panorama Otel   | Muğla     | Suit Oda   |                       13 |              48 |               573147.90
(10 rows)
```

---

## Q02: 3+ Tablo Birleştirme (2/3)

- **Dosya:** `sorgular/Q02_acente_fatura_tahsilat.sql`
- **İş Sorusu:** Acentelerin oluşturduğu faturaların toplam tutarı, tahsil edilen toplam ödeme ve kalan açık bakiye tutarları nedir?
- **ER Yolu:** `acente --(EER)--> misafir --(1:N)--> rezervasyon --(1:1)--> fatura --(1:N)--> odeme`

```sql
-- Q02: 3+ Tablo Birleştirme (2/3)
-- İş sorusu: Acentelerin oluşturduğu faturaların toplam tutarı, tahsil edilen toplam ödeme
--            ve kalan açık bakiye tutarları nedir?
-- ER yolu: acente --(EER)--> misafir --(1:N)--> rezervasyon --(1:1)--> fatura --(1:N)--> odeme

SELECT
    a.unvan AS acente_unvani,
    a.tursab_belge_no,
    a.komisyon_orani,
    COUNT(DISTINCT f.fatura_id) AS fatura_sayisi,
    SUM(f.genel_toplam) AS toplam_faturalanan,
    COALESCE(SUM(od.odenen), 0.00) AS toplam_tahsilat,
    SUM(f.genel_toplam) - COALESCE(SUM(od.odenen), 0.00) AS kalan_bakiye
FROM acente a
JOIN misafir m ON m.misafir_id = a.misafir_id
JOIN rezervasyon r ON r.misafir_id = m.misafir_id
JOIN fatura f ON f.rezervasyon_id = r.rezervasyon_id
LEFT JOIN (
    SELECT fatura_id, SUM(tutar) AS odenen
    FROM odeme
    GROUP BY fatura_id
) od ON od.fatura_id = f.fatura_id
GROUP BY a.misafir_id, a.unvan, a.tursab_belge_no, a.komisyon_orani
ORDER BY toplam_faturalanan DESC
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
acente_unvani          | tursab_belge_no | komisyon_orani | fatura_sayisi | toplam_faturalanan | toplam_tahsilat | kalan_bakiye 
--------------------------------+-----------------+----------------+---------------+--------------------+-----------------+--------------
 Sentetik Turizm Acente 07 Ltd. | TRS-2007        |          15.00 |            10 |          456937.69 |       413625.19 |     43312.50
 Sentetik Turizm Acente 05 Ltd. | TRS-2005        |          13.00 |             9 |          383437.73 |       341205.98 |     42231.75
 Sentetik Turizm Acente 09 Ltd. | TRS-2009        |           9.00 |             8 |          257668.18 |       257668.18 |         0.00
 Sentetik Turizm Acente 12 Ltd. | TRS-2012        |          12.00 |            11 |          239808.97 |       231469.21 |      8339.76
 Sentetik Turizm Acente 03 Ltd. | TRS-2003        |          11.00 |             8 |          220219.67 |       220219.67 |         0.00
 Sentetik Turizm Acente 04 Ltd. | TRS-2004        |          12.00 |             9 |          213652.73 |       213652.73 |         0.00
 Sentetik Turizm Acente 11 Ltd. | TRS-2011        |          11.00 |             5 |          213311.67 |       213311.67 |         0.00
 Sentetik Turizm Acente 01 Ltd. | TRS-2001        |           9.00 |             8 |          200949.42 |       200949.42 |         0.00
 Sentetik Turizm Acente 18 Ltd. | TRS-2018        |          10.00 |             7 |          200728.61 |       200728.61 |         0.00
 Sentetik Turizm Acente 14 Ltd. | TRS-2014        |          14.00 |             6 |          190672.68 |       190672.68 |         0.00
(10 rows)
```

---

## Q03: 3+ Tablo Birleştirme (3/3)

- **Dosya:** `sorgular/Q03_sezon_gecisli_konaklamalar.sql`
- **İş Sorusu:** Birden fazla sezon dönemini kapsayan (sezon geçişli) aktif konaklamalar hangileridir ve hangi sezonları kesmektedir?
- **ER Yolu:** `rezervasyon --(1:N)--> rezervasyon_odasi --(N:1)--> oda --(N:1)--> oda_tipi --(1:N)--> sezon_fiyati --(N:1)--> sezon`

```sql
-- Q03: 3+ Tablo Birleştirme (3/3)
-- İş sorusu: Birden fazla sezon dönemini kapsayan (sezon geçişli) aktif konaklamalar hangileridir
--            ve hangi sezonları kesmektedir?
-- ER yolu: rezervasyon --(1:N)--> rezervasyon_odasi --(N:1)--> oda --(N:1)--> oda_tipi --(1:N)--> sezon_fiyati --(N:1)--> sezon

SELECT
    r.rezervasyon_kodu,
    t.ad AS tesis_adi,
    ro.oda_no,
    ot.ad AS oda_tipi,
    ro.giris_tarihi,
    ro.cikis_tarihi,
    COUNT(DISTINCT s.sezon_id) AS kesisen_sezon_sayisi,
    STRING_AGG(DISTINCT s.ad, ' -> ' ORDER BY s.ad) AS sezonlar,
    ro.konaklama_tutari
FROM rezervasyon r
JOIN rezervasyon_odasi ro ON ro.rezervasyon_id = r.rezervasyon_id
JOIN oda o ON o.tesis_id = ro.tesis_id AND o.oda_no = ro.oda_no
JOIN oda_tipi ot ON ot.oda_tipi_id = o.oda_tipi_id
JOIN tesis t ON t.tesis_id = o.tesis_id
JOIN sezon_fiyati sf ON sf.oda_tipi_id = ot.oda_tipi_id
    AND daterange(sf.baslangic_tarihi, sf.bitis_tarihi, '[]')
        && daterange(ro.giris_tarihi, ro.cikis_tarihi, '[)')
JOIN sezon s ON s.sezon_id = sf.sezon_id
WHERE ro.durum = 'AKTIF'
GROUP BY r.rezervasyon_kodu, t.ad, ro.oda_no, ot.ad, ro.giris_tarihi, ro.cikis_tarihi, ro.konaklama_tutari
HAVING COUNT(DISTINCT s.sezon_id) >= 2
ORDER BY ro.giris_tarihi, r.rezervasyon_kodu
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
rezervasyon_kodu |      tesis_adi       | oda_no |   oda_tipi   | giris_tarihi | cikis_tarihi | kesisen_sezon_sayisi |              sezonlar              | konaklama_tutari 
------------------+----------------------+--------+--------------+--------------+--------------+----------------------+------------------------------------+------------------
 RZ-2026-00003    | Akdeniz Yıldızı Otel | 102    | Standart Oda | 2026-04-28   | 2026-05-03   |                    2 | 2026 Kış Sezonu -> 2026 Yaz Sezonu |         12937.50
(1 row)
```

---

## Q04: Anti-Join (NOT EXISTS) (1/2)

- **Dosya:** `sorgular/Q04_rezervasyonsuz_misafirler.sql`
- **İş Sorusu:** Sisteme kayıtlı olup bugüne kadar hiç rezervasyon yapmamış misafirler kimlerdir? (NOT IN yerine NULL-güvenli NOT EXISTS kullanılmıştır.)
- **ER Yolu:** `misafir --(EER)--> bireysel_misafir / acente, misafir --(1:N)--> rezervasyon (anti-join)`

```sql
-- Q04: Anti-Join (NOT EXISTS) (1/2)
-- İş sorusu: Sisteme kayıtlı olup bugüne kadar hiç rezervasyon yapmamış misafirler kimlerdir?
--            (NOT IN yerine NULL-güvenli NOT EXISTS kullanılmıştır.)
-- ER yolu: misafir --(EER)--> bireysel_misafir / acente, misafir --(1:N)--> rezervasyon (anti-join)

SELECT
    m.misafir_id,
    m.misafir_turu,
    COALESCE(bm.ad || ' ' || bm.soyad, a.unvan) AS misafir_adi,
    m.eposta,
    m.ulke,
    m.kayit_zamani::date AS kayit_tarihi
FROM misafir m
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
LEFT JOIN acente a ON a.misafir_id = m.misafir_id
WHERE NOT EXISTS (
    SELECT 1
    FROM rezervasyon r
    WHERE r.misafir_id = m.misafir_id
)
ORDER BY m.misafir_id
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
misafir_id | misafir_turu |          misafir_adi           |             eposta             |   ulke   | kayit_tarihi 
------------+--------------+--------------------------------+--------------------------------+----------+--------------
        141 | ACENTE       | Sentetik Turizm Acente 21 Ltd. | misafir141@ornek-sentetik.test | Türkiye  | 2025-01-22
        142 | ACENTE       | Sentetik Turizm Acente 22 Ltd. | misafir142@ornek-sentetik.test | Hollanda | 2025-01-23
        143 | ACENTE       | Sentetik Turizm Acente 23 Ltd. | misafir143@ornek-sentetik.test | Türkiye  | 2025-01-24
        144 | ACENTE       | Sentetik Turizm Acente 24 Ltd. | misafir144@ornek-sentetik.test | Türkiye  | 2025-01-25
        145 | ACENTE       | Sentetik Turizm Acente 25 Ltd. | misafir145@ornek-sentetik.test | Türkiye  | 2025-01-26
        146 | ACENTE       | Sentetik Turizm Acente 26 Ltd. | misafir146@ornek-sentetik.test | Fransa   | 2025-01-27
        147 | ACENTE       | Sentetik Turizm Acente 27 Ltd. | misafir147@ornek-sentetik.test | Türkiye  | 2025-01-28
        148 | ACENTE       | Sentetik Turizm Acente 28 Ltd. | misafir148@ornek-sentetik.test | Türkiye  | 2025-01-29
        149 | ACENTE       | Sentetik Turizm Acente 29 Ltd. | misafir149@ornek-sentetik.test | Fransa   | 2025-01-30
        150 | ACENTE       | Sentetik Turizm Acente 30 Ltd. | misafir150@ornek-sentetik.test | Türkiye  | 2025-01-31
(10 rows)
```

---

## Q05: Dış Birleştirme (LEFT JOIN) (2/2)

- **Dosya:** `sorgular/Q05_tum_tesisler_left_join.sql`
- **İş Sorusu:** Hiç rezervasyon almamış tesisler dahil tüm tesislerin toplam oda sayısı, aktif rezervasyon sayısı ve konaklama geliri nedir?
- **ER Yolu:** `tesis --(1:N)--> oda --(LEFT 1:N)--> rezervasyon_odasi`

```sql
-- Q05: Dış Birleştirme (LEFT JOIN) (2/2)
-- İş sorusu: Hiç rezervasyon almamış tesisler dahil tüm tesislerin toplam oda sayısı,
--            aktif rezervasyon sayısı ve konaklama geliri nedir?
-- ER yolu: tesis --(1:N)--> oda --(LEFT 1:N)--> rezervasyon_odasi

SELECT
    t.tesis_id,
    t.ad AS tesis_adi,
    t.il,
    t.tesis_turu,
    COUNT(DISTINCT o.oda_no) AS toplam_oda_sayisi,
    COUNT(DISTINCT ro.rezervasyon_id) AS aktif_rezervasyon_sayisi,
    COALESCE(SUM(ro.konaklama_tutari), 0.00) AS toplam_konaklama_geliri
FROM tesis t
LEFT JOIN oda o ON o.tesis_id = t.tesis_id
LEFT JOIN rezervasyon_odasi ro
       ON ro.tesis_id = o.tesis_id
      AND ro.oda_no = o.oda_no
      AND ro.durum = 'AKTIF'
GROUP BY t.tesis_id, t.ad, t.il, t.tesis_turu
ORDER BY aktif_rezervasyon_sayisi ASC, t.tesis_id ASC
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
tesis_id |       tesis_adi        |    il    | tesis_turu | toplam_oda_sayisi | aktif_rezervasyon_sayisi | toplam_konaklama_geliri 
----------+------------------------+----------+------------+-------------------+--------------------------+-------------------------
       20 | Şavşat Yayla Pansiyon  | Artvin   | PANSIYON   |                 9 |                        0 |                    0.00
        4 | Ölüdeniz Panorama Otel | Muğla    | OTEL       |                 9 |                       44 |              1127025.90
        9 | Suriçi Konaklama       | İstanbul | BUTIK      |                 9 |                       45 |              1039521.60
        2 | Kaş Mavisi Butik       | Antalya  | BUTIK      |                 9 |                       46 |               945286.89
        3 | Ege Rüzgarı Resort     | Muğla    | OTEL       |                 9 |                       48 |              1064681.25
        8 | Pera Saray Otel        | İstanbul | OTEL       |                 9 |                       49 |              1152609.39
       19 | Kuşadası Güneş Otel    | Aydın    | OTEL       |                 9 |                       49 |              1002771.92
        1 | Akdeniz Yıldızı Otel   | Antalya  | OTEL       |                 9 |                       50 |              1095075.00
       11 | Karadeniz İncisi Otel  | Trabzon  | OTEL       |                 9 |                       50 |              1111441.50
       17 | Uludağ Zirve Otel      | Bursa    | OTEL       |                 9 |                       50 |              1297725.01
(10 rows)
```

---

## Q06: GROUP BY + HAVING (1/2)

- **Dosya:** `sorgular/Q06_yuksek_cirolu_tesisler_having.sql`
- **İş Sorusu:** En az 50 aktif oda rezervasyonu almış ve ortalama konaklama tutarı 15.000 TL'nin üzerinde olan tesisler hangileridir?
- **ER Yolu:** `tesis --(1:N)--> rezervasyon_odasi`

```sql
-- Q06: GROUP BY + HAVING (1/2)
-- İş sorusu: En az 50 aktif oda rezervasyonu almış ve ortalama konaklama tutarı
--            15.000 TL'nin üzerinde olan tesisler hangileridir?
-- ER yolu: tesis --(1:N)--> rezervasyon_odasi

SELECT
    t.tesis_id,
    t.ad AS tesis_adi,
    t.il,
    COUNT(*) AS aktif_oda_rezervasyonu,
    ROUND(AVG(ro.konaklama_tutari), 2) AS ortalama_konaklama_tutari,
    SUM(ro.konaklama_tutari) AS toplam_konaklama_geliri
FROM tesis t
JOIN rezervasyon_odasi ro ON ro.tesis_id = t.tesis_id
WHERE ro.durum = 'AKTIF'
GROUP BY t.tesis_id, t.ad, t.il
HAVING COUNT(*) >= 50
   AND AVG(ro.konaklama_tutari) > 15000.00
ORDER BY ortalama_konaklama_tutari DESC
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
tesis_id |        tesis_adi        |    il     | aktif_oda_rezervasyonu | ortalama_konaklama_tutari | toplam_konaklama_geliri 
----------+-------------------------+-----------+------------------------+---------------------------+-------------------------
        6 | Alaçatı Taş Konak       | İzmir     |                     57 |                  27143.08 |              1547155.35
       13 | Kapadokya Kaya Suit     | Nevşehir  |                     61 |                  26859.53 |              1638431.25
       17 | Uludağ Zirve Otel       | Bursa     |                     50 |                  25954.50 |              1297725.01
       14 | Göreme Vadi Butik       | Nevşehir  |                     59 |                  25695.28 |              1516021.65
       10 | Uzungöl Sedir Pansiyon  | Trabzon   |                     53 |                  25190.11 |              1335075.60
       16 | Cunda Zeytin Butik      | Balıkesir |                     63 |                  24833.11 |              1564485.98
       18 | Sapanca Doğa Resort     | Sakarya   |                     57 |                  23578.89 |              1343996.55
        5 | Marmaris Liman Pansiyon | Muğla     |                     56 |                  22900.22 |              1282412.25
       11 | Karadeniz İncisi Otel   | Trabzon   |                     50 |                  22228.83 |              1111441.50
        7 | Urla Bağ Pansiyon       | İzmir     |                     71 |                  22081.37 |              1567776.99
(10 rows)
```

---

## Q07: GROUP BY + HAVING (2/2)

- **Dosya:** `sorgular/Q07_sadik_misafirler_having.sql`
- **İş Sorusu:** En az 8 iptal edilmemiş rezervasyon yapan en sadık misafirler kimlerdir ve toplam fatura tutarları ne kadardır?
- **ER Yolu:** `misafir --(EER)--> bireysel_misafir / acente, misafir --(1:N)--> rezervasyon --(1:1)--> fatura`

```sql
-- Q07: GROUP BY + HAVING (2/2)
-- İş sorusu: En az 8 iptal edilmemiş rezervasyon yapan en sadık misafirler kimlerdir
--            ve toplam fatura tutarları ne kadardır?
-- ER yolu: misafir --(EER)--> bireysel_misafir / acente, misafir --(1:N)--> rezervasyon --(1:1)--> fatura

SELECT
    m.misafir_id,
    m.misafir_turu,
    COALESCE(bm.ad || ' ' || bm.soyad, a.unvan) AS misafir_adi,
    COUNT(r.rezervasyon_id) AS rezervasyon_sayisi,
    COALESCE(SUM(f.genel_toplam), 0.00) AS toplam_fatura_tutari
FROM misafir m
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
LEFT JOIN acente a ON a.misafir_id = m.misafir_id
JOIN rezervasyon r ON r.misafir_id = m.misafir_id
LEFT JOIN fatura f ON f.rezervasyon_id = r.rezervasyon_id
WHERE r.durum <> 'IPTAL'
GROUP BY m.misafir_id, m.misafir_turu, bm.ad, bm.soyad, a.unvan
HAVING COUNT(r.rezervasyon_id) >= 8
ORDER BY rezervasyon_sayisi DESC, toplam_fatura_tutari DESC
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
misafir_id | misafir_turu | misafir_adi  | rezervasyon_sayisi | toplam_fatura_tutari 
------------+--------------+--------------+--------------------+----------------------
        117 | BIREYSEL     | Sude Aslan   |                 14 |            338644.90
         55 | BIREYSEL     | Selin Yıldız |                 13 |            492393.77
          9 | BIREYSEL     | Defne Öztürk |                 13 |            351410.95
         50 | BIREYSEL     | Ege Kılıç    |                 13 |            309978.08
          8 | BIREYSEL     | Burak Şahin  |                 12 |            435500.33
         24 | BIREYSEL     | Barış Çetin  |                 12 |            424758.35
         35 | BIREYSEL     | Irmak Yıldız |                 12 |            371792.52
        113 | BIREYSEL     | Ece Korkmaz  |                 12 |            335126.17
         49 | BIREYSEL     | Deniz Öztürk |                 12 |            298085.26
        110 | BIREYSEL     | Emre Kılıç   |                 12 |            254906.63
(10 rows)
```

---

## Q08: İlişkili Alt Sorgu (Correlated Subquery)

- **Dosya:** `sorgular/Q08_ortalamanin_ustunde_rezervasyonlar.sql`
- **İş Sorusu:** Konaklama tutarı, bağlı olduğu tesisin kendi ortalama konaklama tutarının en az 2 katı olan yüksek değerli oda rezervasyonları hangileridir?
- **ER Yolu:** `rezervasyon --(1:N)--> rezervasyon_odasi --(N:1)--> tesis`

```sql
-- Q08: İlişkili Alt Sorgu (Correlated Subquery)
-- İş sorusu: Konaklama tutarı, bağlı olduğu tesisin kendi ortalama konaklama tutarının
--            en az 2 katı olan yüksek değerli oda rezervasyonları hangileridir?
-- ER yolu: rezervasyon --(1:N)--> rezervasyon_odasi --(N:1)--> tesis

SELECT
    r.rezervasyon_kodu,
    t.ad AS tesis_adi,
    ro.oda_no,
    ro.giris_tarihi,
    ro.cikis_tarihi,
    ro.konaklama_tutari,
    (
        SELECT ROUND(AVG(ro2.konaklama_tutari), 2)
        FROM rezervasyon_odasi ro2
        WHERE ro2.tesis_id = ro.tesis_id
          AND ro2.durum = 'AKTIF'
    ) AS tesis_ortalamasi
FROM rezervasyon_odasi ro
JOIN rezervasyon r ON r.rezervasyon_id = ro.rezervasyon_id
JOIN tesis t ON t.tesis_id = ro.tesis_id
WHERE ro.durum = 'AKTIF'
  AND ro.konaklama_tutari >= 2.0 * (
      SELECT AVG(ro2.konaklama_tutari)
      FROM rezervasyon_odasi ro2
      WHERE ro2.tesis_id = ro.tesis_id
        AND ro2.durum = 'AKTIF'
  )
ORDER BY ro.konaklama_tutari DESC
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
rezervasyon_kodu |       tesis_adi        | oda_no | giris_tarihi | cikis_tarihi | konaklama_tutari | tesis_ortalamasi 
------------------+------------------------+--------+--------------+--------------+------------------+------------------
 RZ-2026-00596    | Göreme Vadi Butik      | 302    | 2026-07-12   | 2026-07-19   |        132678.00 |         25695.28
 RZ-2026-00831    | Uludağ Zirve Otel      | 303    | 2026-08-20   | 2026-08-27   |        113400.00 |         25954.50
 RZ-2026-00220    | Akdeniz Yıldızı Otel   | 301    | 2026-07-10   | 2026-07-17   |        113400.00 |         21901.50
 RZ-2026-00450    | Kapadokya Kaya Suit    | 302    | 2026-05-16   | 2026-05-23   |        113400.00 |         26859.53
 RZ-2026-00834    | Göreme Vadi Butik      | 301    | 2026-06-16   | 2026-06-23   |        106142.40 |         25695.28
 RZ-2025-01122    | Ölüdeniz Panorama Otel | 302    | 2025-06-02   | 2025-06-09   |         97297.20 |         25614.23
 RZ-2026-00044    | Ölüdeniz Panorama Otel | 301    | 2026-07-09   | 2026-07-14   |         94770.00 |         25614.23
 RZ-2026-00608    | Pera Saray Otel        | 202    | 2026-06-16   | 2026-06-23   |         94500.00 |         23522.64
 RZ-2026-00276    | Ölüdeniz Panorama Otel | 302    | 2026-12-08   | 2026-12-15   |         92137.50 |         25614.23
 RZ-2025-00854    | Urla Bağ Pansiyon      | 303    | 2025-07-21   | 2025-07-28   |         90644.40 |         22081.37
(10 rows)
```

---

## Q09: Küme İşlemi (INTERSECT)

- **Dosya:** `sorgular/Q09_kume_islemi_iki_yil_misafir.sql`
- **İş Sorusu:** Hem 2025 hem de 2026 yılında iptal edilmemiş rezervasyon yapmış sadık misafirler kimlerdir?
- **ER Yolu:** `misafir --(EER)--> bireysel_misafir / acente, misafir --(1:N)--> rezervasyon --(1:N)--> rezervasyon_odasi`

```sql
-- Q09: Küme İşlemi (INTERSECT)
-- İş sorusu: Hem 2025 hem de 2026 yılında iptal edilmemiş rezervasyon yapmış sadık misafirler kimlerdir?
-- ER yolu: misafir --(EER)--> bireysel_misafir / acente, misafir --(1:N)--> rezervasyon --(1:N)--> rezervasyon_odasi

WITH iki_yilda_gelen AS (
    SELECT r.misafir_id
    FROM rezervasyon r
    JOIN rezervasyon_odasi ro ON ro.rezervasyon_id = r.rezervasyon_id
    WHERE r.durum <> 'IPTAL'
      AND ro.durum = 'AKTIF'
      AND ro.giris_tarihi BETWEEN DATE '2025-01-01' AND DATE '2025-12-31'
    INTERSECT
    SELECT r.misafir_id
    FROM rezervasyon r
    JOIN rezervasyon_odasi ro ON ro.rezervasyon_id = r.rezervasyon_id
    WHERE r.durum <> 'IPTAL'
      AND ro.durum = 'AKTIF'
      AND ro.giris_tarihi BETWEEN DATE '2026-01-01' AND DATE '2026-12-31'
)
SELECT
    m.misafir_id,
    m.misafir_turu,
    COALESCE(bm.ad || ' ' || bm.soyad, a.unvan) AS misafir_adi,
    m.ulke,
    COUNT(r.rezervasyon_id) AS toplam_aktif_rezervasyon
FROM iki_yilda_gelen iyg
JOIN misafir m ON m.misafir_id = iyg.misafir_id
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
LEFT JOIN acente a ON a.misafir_id = m.misafir_id
JOIN rezervasyon r ON r.misafir_id = m.misafir_id AND r.durum <> 'IPTAL'
GROUP BY m.misafir_id, m.misafir_turu, bm.ad, bm.soyad, a.unvan, m.ulke
ORDER BY toplam_aktif_rezervasyon DESC, m.misafir_id
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
misafir_id | misafir_turu | misafir_adi  |   ulke    | toplam_aktif_rezervasyon 
------------+--------------+--------------+-----------+--------------------------
        117 | BIREYSEL     | Sude Aslan   | Türkiye   |                       14
          9 | BIREYSEL     | Defne Öztürk | Hollanda  |                       13
         50 | BIREYSEL     | Ege Kılıç    | Türkiye   |                       13
         55 | BIREYSEL     | Selin Yıldız | Türkiye   |                       13
          8 | BIREYSEL     | Burak Şahin  | Türkiye   |                       12
         24 | BIREYSEL     | Barış Çetin  | Almanya   |                       12
         35 | BIREYSEL     | Irmak Yıldız | Türkiye   |                       12
         49 | BIREYSEL     | Deniz Öztürk | Almanya   |                       12
         92 | BIREYSEL     | Ozan Özkan   | İngiltere |                       12
        110 | BIREYSEL     | Emre Kılıç   | Fransa    |                       12
(10 rows)
```

---

## Q10: İlişkisel Bölme ("… hepsini alan" — Double NOT EXISTS)

- **Dosya:** `sorgular/Q10_bolme_tum_hizmetleri_alanlar.sql`
- **İş Sorusu:** Konakladığı tesiste sunulan tüm aktif ek hizmetlerin hepsini birden satın almış rezervasyonlar hangileridir?
- **ER Yolu:** `rezervasyon --(1:N)--> rezervasyon_odasi --(N:1)--> tesis --(1:N)--> ek_hizmet <--(N:1)-- rezervasyon_hizmet`

```sql
-- Q10: İlişkisel Bölme ("… hepsini alan" — Double NOT EXISTS)
-- İş sorusu: Konakladığı tesiste sunulan tüm aktif ek hizmetlerin hepsini birden satın almış
--            rezervasyonlar hangileridir?
-- ER yolu: rezervasyon --(1:N)--> rezervasyon_odasi --(N:1)--> tesis --(1:N)--> ek_hizmet <--(N:1)-- rezervasyon_hizmet

SELECT DISTINCT
    r.rezervasyon_id,
    r.rezervasyon_kodu,
    t.ad AS tesis_adi,
    COALESCE(bm.ad || ' ' || bm.soyad, a.unvan) AS misafir_adi,
    (
        SELECT COUNT(*)
        FROM ek_hizmet eh
        WHERE eh.tesis_id = t.tesis_id AND eh.aktif_mi = true
    ) AS tesis_aktif_hizmet_sayisi
FROM rezervasyon r
JOIN rezervasyon_odasi ro ON ro.rezervasyon_id = r.rezervasyon_id AND ro.durum = 'AKTIF'
JOIN tesis t ON t.tesis_id = ro.tesis_id
JOIN misafir m ON m.misafir_id = r.misafir_id
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
LEFT JOIN acente a ON a.misafir_id = m.misafir_id
WHERE r.durum <> 'IPTAL'
  AND EXISTS (
      SELECT 1 FROM ek_hizmet eh
      WHERE eh.tesis_id = t.tesis_id AND eh.aktif_mi = true
  )
  AND NOT EXISTS (
      SELECT 1
      FROM ek_hizmet eh
      WHERE eh.tesis_id = t.tesis_id
        AND eh.aktif_mi = true
        AND NOT EXISTS (
            SELECT 1
            FROM rezervasyon_hizmet rh
            WHERE rh.rezervasyon_id = r.rezervasyon_id
              AND rh.hizmet_id = eh.hizmet_id
        )
  )
ORDER BY r.rezervasyon_id
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
rezervasyon_id | rezervasyon_kodu |        tesis_adi        |          misafir_adi           | tesis_aktif_hizmet_sayisi 
----------------+------------------+-------------------------+--------------------------------+---------------------------
              1 | RZ-2026-00001    | Akdeniz Yıldızı Otel    | Deniz Çelik                    |                         3
              2 | RZ-2026-00002    | Akdeniz Yıldızı Otel    | Ege Aydın                      |                         3
              3 | RZ-2026-00003    | Akdeniz Yıldızı Otel    | Mert Doğan                     |                         3
              4 | RZ-2026-00004    | Kaş Mavisi Butik        | Sentetik Turizm Acente 01 Ltd. |                         3
             91 | RZ-2026-00091    | Ege Rüzgarı Resort      | Selin Şimşek                   |                         3
            181 | RZ-2026-00181    | Pera Saray Otel         | Tolga Kılıç                    |                         3
            271 | RZ-2025-00271    | Karadeniz İncisi Otel   | Derya Doğan                    |                         3
            361 | RZ-2026-00361    | Uzungöl Sedir Pansiyon  | Ozan Çetin                     |                         3
            541 | RZ-2026-00541    | Marmaris Liman Pansiyon | Emre Aydın                     |                         3
            631 | RZ-2025-00631    | Ölüdeniz Panorama Otel  | Barış Özkan                    |                         3
(10 rows)
```

---

## Q11: Özyinelemeli Sorgu (WITH RECURSIVE — Öz-ilişki üzerinde)

- **Dosya:** `sorgular/Q11_grup_rezervasyon_recursive.sql`
- **İş Sorusu:** Grup rezervasyonlarının kök ana rezervasyondan başlayarak tüm alt ve alt-alt rezervasyon hiyerarşisi (düzey ve izlenen yol) nedir?
- **ER Yolu:** `rezervasyon --(öz-ilişki 1:N)--> rezervasyon --(N:1)--> misafir --(EER)--> acente`

```sql
-- Q11: Özyinelemeli Sorgu (WITH RECURSIVE — Öz-ilişki üzerinde)
-- İş sorusu: Grup rezervasyonlarının kök ana rezervasyondan başlayarak tüm alt ve alt-alt
--            rezervasyon hiyerarşisi (düzey ve izlenen yol) nedir?
-- ER yolu: rezervasyon --(öz-ilişki 1:N)--> rezervasyon --(N:1)--> misafir --(EER)--> acente

WITH RECURSIVE grup_agaci AS (
    -- Kök ana rezervasyonlar (en az bir alt rezervasyonu olanlar)
    SELECT
        r.rezervasyon_id AS kok_rezervasyon_id,
        r.rezervasyon_id,
        r.rezervasyon_kodu,
        r.ana_rezervasyon_id,
        r.misafir_id,
        r.durum,
        1 AS duzey,
        r.rezervasyon_kodu::text AS hiyerarsi_yolu
    FROM rezervasyon r
    WHERE r.ana_rezervasyon_id IS NULL
      AND EXISTS (
          SELECT 1 FROM rezervasyon alt WHERE alt.ana_rezervasyon_id = r.rezervasyon_id
      )

    UNION ALL

    SELECT
        g.kok_rezervasyon_id,
        c.rezervasyon_id,
        c.rezervasyon_kodu,
        c.ana_rezervasyon_id,
        c.misafir_id,
        c.durum,
        g.duzey + 1 AS duzey,
        g.hiyerarsi_yolu || ' -> ' || c.rezervasyon_kodu
    FROM rezervasyon c
    JOIN grup_agaci g ON c.ana_rezervasyon_id = g.rezervasyon_id
)
SELECT
    ga.kok_rezervasyon_id,
    ga.duzey,
    ga.rezervasyon_kodu,
    ga.durum,
    COALESCE(a.unvan, bm.ad || ' ' || bm.soyad) AS misafir_adi,
    ga.hiyerarsi_yolu
FROM grup_agaci ga
JOIN misafir m ON m.misafir_id = ga.misafir_id
LEFT JOIN acente a ON a.misafir_id = m.misafir_id
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
ORDER BY ga.kok_rezervasyon_id, ga.duzey, ga.rezervasyon_id
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
kok_rezervasyon_id | duzey | rezervasyon_kodu |     durum     |          misafir_adi           |                 hiyerarsi_yolu                  
--------------------+-------+------------------+---------------+--------------------------------+-------------------------------------------------
                  4 |     1 | RZ-2026-00004    | CIKIS_YAPILDI | Sentetik Turizm Acente 01 Ltd. | RZ-2026-00004
                  4 |     2 | RZ-2026-00005    | CIKIS_YAPILDI | Sentetik Turizm Acente 01 Ltd. | RZ-2026-00004 -> RZ-2026-00005
                  4 |     2 | RZ-2026-00006    | CIKIS_YAPILDI | Sentetik Turizm Acente 01 Ltd. | RZ-2026-00004 -> RZ-2026-00006
                  4 |     2 | RZ-2025-01101    | CIKIS_YAPILDI | Sentetik Turizm Acente 11 Ltd. | RZ-2026-00004 -> RZ-2025-01101
                  4 |     3 | RZ-2026-00007    | CIKIS_YAPILDI | Sentetik Turizm Acente 01 Ltd. | RZ-2026-00004 -> RZ-2026-00005 -> RZ-2026-00007
                  8 |     1 | RZ-2026-00008    | IPTAL         | Sentetik Turizm Acente 02 Ltd. | RZ-2026-00008
                  8 |     2 | RZ-2026-00009    | IPTAL         | Sentetik Turizm Acente 02 Ltd. | RZ-2026-00008 -> RZ-2026-00009
                 12 |     1 | RZ-2025-00012    | CIKIS_YAPILDI | Sentetik Turizm Acente 05 Ltd. | RZ-2025-00012
                 12 |     2 | RZ-2025-00876    | CIKIS_YAPILDI | Sentetik Turizm Acente 04 Ltd. | RZ-2025-00012 -> RZ-2025-00876
                 22 |     1 | RZ-2026-00022    | CIKIS_YAPILDI | Sentetik Turizm Acente 12 Ltd. | RZ-2026-00022
(10 rows)
```

---

## Q12: Pencere Fonksiyonu 1/3 — Sıralama (DENSE_RANK)

- **Dosya:** `sorgular/Q12_pencere_il_bazli_siralama.sql`
- **İş Sorusu:** Her il içinde tesislerin toplam konaklama gelirine göre sıralaması ve il toplamındaki gelir payı (%) nedir?
- **ER Yolu:** `tesis --(1:N)--> rezervasyon_odasi`

```sql
-- Q12: Pencere Fonksiyonu 1/3 — Sıralama (DENSE_RANK)
-- İş sorusu: Her il içinde tesislerin toplam konaklama gelirine göre sıralaması
--            ve il toplamındaki gelir payı (%) nedir?
-- ER yolu: tesis --(1:N)--> rezervasyon_odasi

WITH tesis_gelir AS (
    SELECT
        t.tesis_id,
        t.il,
        t.ad AS tesis_adi,
        COUNT(ro.rezervasyon_odasi_id) AS aktif_konaklama,
        SUM(ro.konaklama_tutari) AS toplam_gelir
    FROM tesis t
    JOIN rezervasyon_odasi ro ON ro.tesis_id = t.tesis_id
    WHERE ro.durum = 'AKTIF'
    GROUP BY t.tesis_id, t.il, t.ad
)
SELECT
    il,
    DENSE_RANK() OVER (PARTITION BY il ORDER BY toplam_gelir DESC) AS il_ici_sira,
    tesis_adi,
    aktif_konaklama,
    toplam_gelir,
    ROUND(
        100.0 * toplam_gelir / SUM(toplam_gelir) OVER (PARTITION BY il),
        2
    ) AS il_gelir_payi_yuzde
FROM tesis_gelir
ORDER BY il, il_ici_sira
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
il     | il_ici_sira |        tesis_adi        | aktif_konaklama | toplam_gelir | il_gelir_payi_yuzde 
-----------+-------------+-------------------------+-----------------+--------------+---------------------
 Antalya   |           1 | Akdeniz Yıldızı Otel    |              50 |   1095075.00 |               53.67
 Antalya   |           2 | Kaş Mavisi Butik        |              46 |    945286.89 |               46.33
 Aydın     |           1 | Kuşadası Güneş Otel     |              49 |   1002771.92 |              100.00
 Balıkesir |           1 | Cunda Zeytin Butik      |              63 |   1564485.98 |              100.00
 Bursa     |           1 | Uludağ Zirve Otel       |              50 |   1297725.01 |              100.00
 Muğla     |           1 | Marmaris Liman Pansiyon |              56 |   1282412.25 |               36.91
 Muğla     |           2 | Ölüdeniz Panorama Otel  |              44 |   1127025.90 |               32.44
 Muğla     |           3 | Ege Rüzgarı Resort      |              48 |   1064681.25 |               30.65
 Nevşehir  |           1 | Kapadokya Kaya Suit     |              61 |   1638431.25 |               51.94
 Nevşehir  |           2 | Göreme Vadi Butik       |              59 |   1516021.65 |               48.06
(10 rows)
```

---

## Q13: Pencere Fonksiyonu 2/3 — Dönem Karşılaştırması (LAG)

- **Dosya:** `sorgular/Q13_pencere_aylik_gelir_lag.sql`
- **İş Sorusu:** Aylık toplam konaklama geliri bir önceki aya göre nasıl değişmektedir (aylık fark ve büyüme yüzdesi)?
- **ER Yolu:** `rezervasyon_odasi`

```sql
-- Q13: Pencere Fonksiyonu 2/3 — Dönem Karşılaştırması (LAG)
-- İş sorusu: Aylık toplam konaklama geliri bir önceki aya göre nasıl değişmektedir
--            (aylık fark ve büyüme yüzdesi)?
-- ER yolu: rezervasyon_odasi

WITH aylik AS (
    SELECT
        date_trunc('month', giris_tarihi)::date AS ay,
        COUNT(*) AS rezervasyon_adedi,
        SUM(konaklama_tutari) AS aylik_gelir
    FROM rezervasyon_odasi
    WHERE durum = 'AKTIF'
    GROUP BY date_trunc('month', giris_tarihi)::date
)
SELECT
    ay,
    rezervasyon_adedi,
    aylik_gelir,
    LAG(aylik_gelir) OVER (ORDER BY ay) AS onceki_ay_gelir,
    aylik_gelir - LAG(aylik_gelir) OVER (ORDER BY ay) AS aylik_fark,
    ROUND(
        100.0 * (aylik_gelir - LAG(aylik_gelir) OVER (ORDER BY ay))
        / NULLIF(LAG(aylik_gelir) OVER (ORDER BY ay), 0),
        2
    ) AS degisim_yuzde
FROM aylik
ORDER BY ay
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
ay     | rezervasyon_adedi | aylik_gelir | onceki_ay_gelir | aylik_fark | degisim_yuzde 
------------+-------------------+-------------+-----------------+------------+---------------
 2025-01-01 |                16 |   215649.00 |                 |            |              
 2025-02-01 |                15 |   255390.00 |       215649.00 |   39741.00 |         18.43
 2025-03-01 |                28 |   335064.00 |       255390.00 |   79674.00 |         31.20
 2025-04-01 |                32 |   696429.00 |       335064.00 |  361365.00 |        107.85
 2025-05-01 |                58 |  1637130.83 |       696429.00 |  940701.83 |        135.08
 2025-06-01 |                62 |  1627631.79 |      1637130.83 |   -9499.04 |         -0.58
 2025-07-01 |                61 |  1445563.39 |      1627631.79 | -182068.40 |        -11.19
 2025-08-01 |                64 |  1638400.50 |      1445563.39 |  192837.11 |         13.34
 2025-09-01 |                56 |  1274451.75 |      1638400.50 | -363948.75 |        -22.21
 2025-10-01 |                27 |   417967.50 |      1274451.75 | -856484.25 |        -67.20
(10 rows)
```

---

## Q14: Pencere Fonksiyonu 3/3 — Birikimli Toplam (SUM() OVER)

- **Dosya:** `sorgular/Q14_pencere_birikimli_tahsilat.sql`
- **İş Sorusu:** 2026 yılı boyunca aylık tahsilat tutarları ve yıl başından ilgili aya kadar birikimli (kümülatif) tahsilat toplamı nedir?
- **ER Yolu:** `odeme`

```sql
-- Q14: Pencere Fonksiyonu 3/3 — Birikimli Toplam (SUM() OVER)
-- İş sorusu: 2026 yılı boyunca aylık tahsilat tutarları ve yıl başından ilgili aya kadar
--            birikimli (kümülatif) tahsilat toplamı nedir?
-- ER yolu: odeme

WITH aylik_odeme AS (
    SELECT
        date_trunc('month', odeme_zamani AT TIME ZONE 'Europe/Istanbul')::date AS ay,
        COUNT(*) AS odeme_sayisi,
        SUM(tutar) AS aylik_tahsilat
    FROM odeme
    WHERE odeme_zamani >= TIMESTAMPTZ '2026-01-01 00:00:00+03'
      AND odeme_zamani <  TIMESTAMPTZ '2027-01-01 00:00:00+03'
    GROUP BY date_trunc('month', odeme_zamani AT TIME ZONE 'Europe/Istanbul')::date
)
SELECT
    ay,
    odeme_sayisi,
    aylik_tahsilat,
    SUM(aylik_tahsilat) OVER (
        ORDER BY ay
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS birikimli_tahsilat
FROM aylik_odeme
ORDER BY ay
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
ay     | odeme_sayisi | aylik_tahsilat | birikimli_tahsilat 
------------+--------------+----------------+--------------------
 2026-01-01 |           20 |      318606.42 |          318606.42
 2026-02-01 |           24 |      484298.27 |          802904.69
 2026-03-01 |           22 |      369872.75 |         1172777.44
 2026-04-01 |           32 |      622359.54 |         1795136.98
 2026-05-01 |           49 |     1344165.02 |         3139302.00
 2026-06-01 |           89 |     2602431.04 |         5741733.04
 2026-07-01 |          136 |     3402348.18 |         9144081.22
 2026-08-01 |           95 |     2492735.41 |        11636816.63
 2026-09-01 |           66 |     1542962.74 |        13179779.37
 2026-10-01 |           41 |      804602.16 |        13984381.53
(10 rows)
```

---

## Q15: MERGE (Upsert) Sorgusu

- **Dosya:** `sorgular/Q15_merge_sezon_fiyati.sql`
- **İş Sorusu:** Tesis 1'in 2026 Sonbahar sezonu oda tipi fiyatlarını yeni tarife listesine göre tek atomik MERGE komutuyla güncelle (varsa güncelle, yoksa ekle).
- **ER Yolu:** `sezon_fiyati --(N:1)--> oda_tipi, sezon_fiyati --(N:1)--> sezon`

```sql
-- Q15: MERGE (Upsert) Sorgusu
-- İş sorusu: Tesis 1'in 2026 Sonbahar sezonu oda tipi fiyatlarını yeni tarife listesine göre
--            tek atomik MERGE komutuyla güncelle (varsa güncelle, yoksa ekle).
-- ER yolu: sezon_fiyati --(N:1)--> oda_tipi, sezon_fiyati --(N:1)--> sezon
-- Not: Çalıştırma veritabanını değiştirmemek için BEGIN ... ROLLBACK içinde gösterilmiştir.

BEGIN;

WITH yeni_tarife (oda_tipi_id, sezon_id, baslangic_tarihi, bitis_tarihi, gecelik_fiyat) AS (
    VALUES
        (1, 6, DATE '2026-10-01', DATE '2026-12-31', 2500.00::numeric(12,2)),
        (2, 6, DATE '2026-10-01', DATE '2026-12-31', 3950.00::numeric(12,2)),
        (3, 6, DATE '2026-10-01', DATE '2026-12-31', 5900.00::numeric(12,2))
)
MERGE INTO sezon_fiyati AS hedef
USING yeni_tarife AS kaynak
   ON hedef.oda_tipi_id = kaynak.oda_tipi_id
  AND hedef.sezon_id    = kaynak.sezon_id
WHEN MATCHED THEN
    UPDATE SET gecelik_fiyat = kaynak.gecelik_fiyat
WHEN NOT MATCHED THEN
    INSERT (oda_tipi_id, sezon_id, baslangic_tarihi, bitis_tarihi, gecelik_fiyat)
    VALUES (kaynak.oda_tipi_id, kaynak.sezon_id, kaynak.baslangic_tarihi, kaynak.bitis_tarihi, kaynak.gecelik_fiyat);

SELECT
    sf.sezon_fiyati_id,
    ot.ad AS oda_tipi,
    s.ad AS sezon_adi,
    sf.baslangic_tarihi,
    sf.bitis_tarihi,
    sf.gecelik_fiyat
FROM sezon_fiyati sf
JOIN oda_tipi ot ON ot.oda_tipi_id = sf.oda_tipi_id
JOIN sezon s ON s.sezon_id = sf.sezon_id
WHERE sf.sezon_id = 6
ORDER BY sf.oda_tipi_id
LIMIT 10;

ROLLBACK;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
BEGIN
MERGE 3
 sezon_fiyati_id |   oda_tipi   |      sezon_adi       | baslangic_tarihi | bitis_tarihi | gecelik_fiyat 
-----------------+--------------+----------------------+------------------+--------------+---------------
               6 | Standart Oda | 2026 Sonbahar Sezonu | 2026-10-01       | 2026-12-31   |       2500.00
              12 | Aile Odası   | 2026 Sonbahar Sezonu | 2026-10-01       | 2026-12-31   |       3950.00
              18 | Suit Oda     | 2026 Sonbahar Sezonu | 2026-10-01       | 2026-12-31   |       5900.00
(3 rows)

ROLLBACK
```

---

## Q16: JSONB Sorgusu

- **Dosya:** `sorgular/Q16_jsonb_oda_ozellikleri.sql`
- **İş Sorusu:** JSONB özelliklerinde hem jakuzi hem deniz manzarası bulunan (ozellikler @> '{"jakuzi": true, "deniz_manzara": true}') oda tiplerinin tesis bazında 2026 yılı aktif rezervasyon sayısı ve ortalama konaklama geliri nedir?
- **ER Yolu:** `tesis --(1:N)--> oda_tipi --(1:N)--> oda --(1:N)--> rezervasyon_odasi`

```sql
-- Q16: JSONB Sorgusu
-- İş sorusu: JSONB özelliklerinde hem jakuzi hem deniz manzarası bulunan (ozellikler @> '{"jakuzi": true, "deniz_manzara": true}')
--            oda tiplerinin tesis bazında 2026 yılı aktif rezervasyon sayısı ve ortalama konaklama geliri nedir?
-- ER yolu: tesis --(1:N)--> oda_tipi --(1:N)--> oda --(1:N)--> rezervasyon_odasi

SELECT
    t.ad AS tesis_adi,
    t.il,
    ot.ad AS oda_tipi,
    ot.kapasite,
    ot.ozellikler->>'jakuzi' AS jakuzi,
    ot.ozellikler->>'deniz_manzara' AS deniz_manzara,
    COUNT(ro.rezervasyon_odasi_id) AS rez_2026_sayisi,
    ROUND(AVG(ro.konaklama_tutari), 2) AS ort_konaklama_tutari
FROM oda_tipi ot
JOIN tesis t ON t.tesis_id = ot.tesis_id
JOIN oda o ON o.tesis_id = ot.tesis_id AND o.oda_tipi_id = ot.oda_tipi_id
JOIN rezervasyon_odasi ro ON ro.tesis_id = o.tesis_id AND ro.oda_no = o.oda_no
WHERE ot.ozellikler @> '{"jakuzi": true, "deniz_manzara": true}'::jsonb
  AND ro.durum = 'AKTIF'
  AND ro.giris_tarihi BETWEEN DATE '2026-01-01' AND DATE '2026-12-31'
GROUP BY t.ad, t.il, ot.oda_tipi_id, ot.ad, ot.kapasite, ot.ozellikler
ORDER BY ort_konaklama_tutari DESC
LIMIT 10;
```

**İlk 10 Satır Çıktısı (PostgreSQL 18.4):**

```text
tesis_adi        |    il    | oda_tipi | kapasite | jakuzi | deniz_manzara | rez_2026_sayisi | ort_konaklama_tutari 
-------------------------+----------+----------+----------+--------+---------------+-----------------+----------------------
 Uludağ Zirve Otel       | Bursa    | Suit Oda |        3 | true   | true          |               8 |             53775.00
 Kapadokya Kaya Suit     | Nevşehir | Suit Oda |        3 | true   | true          |               9 |             52250.00
 Göreme Vadi Butik       | Nevşehir | Suit Oda |        3 | true   | true          |               9 |             52041.60
 Ölüdeniz Panorama Otel  | Muğla    | Suit Oda |        3 | true   | true          |               6 |             51509.25
 Suriçi Konaklama        | İstanbul | Suit Oda |        3 | true   | true          |               3 |             45489.60
 Marmaris Liman Pansiyon | Muğla    | Suit Oda |        3 | true   | true          |               8 |             43213.05
 Karadeniz İncisi Otel   | Trabzon  | Suit Oda |        3 | true   | true          |               6 |             42049.80
 Sapanca Doğa Resort     | Sakarya  | Suit Oda |        3 | true   | true          |               9 |             40552.20
 Alaçatı Taş Konak       | İzmir    | Suit Oda |        3 | true   | true          |              11 |             39870.41
 Akdeniz Yıldızı Otel    | Antalya  | Suit Oda |        3 | true   | true          |               5 |             37350.00
(10 rows)
```

---

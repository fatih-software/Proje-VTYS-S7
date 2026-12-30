-- Modül M5 — 8 Analitik Rapor (Yıldız Şema: dw.f_konaklama_geliri + 4 Boyut)
-- Kapsam: ROLLUP (×1), CUBE/GROUPING SETS (×1), Hareketli Ortalama, Yüzdelik (percentile_cont + ntile),
--         Kohort/Tutma Analizi, Dönem Karşılaştırması (LAG), Grup İçi İlk N, İptal & MV Raporu.

-- =====================================================================
-- R1: ROLLUP (1/2) — Yıl -> İl -> Tesis Türü Hiyerarşik Gelir Alt Toplamları
-- =====================================================================
\echo '=== R1: ROLLUP (Yil -> Il -> Tesis Turu) ==='
SELECT
    COALESCE(dt.yil::text, 'GENEL TOPLAM') AS yil,
    CASE WHEN GROUPING(dto.il) = 1 THEN 'TUM ILLER' ELSE dto.il END AS il,
    CASE WHEN GROUPING(dto.tesis_turu) = 1 THEN 'TUM TURLER' ELSE dto.tesis_turu END AS tesis_turu,
    COUNT(*) AS aktif_konaklama,
    SUM(f.gece_sayisi) AS toplam_gece,
    SUM(f.toplam_gelir) AS toplam_gelir
FROM dw.f_konaklama_geliri f
JOIN dw.d_tarih dt ON dt.tarih_id = f.tarih_id
JOIN dw.d_tesis_oda dto ON dto.tesis_id = f.tesis_id AND dto.oda_no = f.oda_no
WHERE f.oda_durumu = 'AKTIF'
GROUP BY ROLLUP (dt.yil, dto.il, dto.tesis_turu)
ORDER BY GROUPING(dt.yil), dt.yil, GROUPING(dto.il), toplam_gelir DESC
LIMIT 15;

-- =====================================================================
-- R2: GROUPING SETS / CUBE (2/2) — Mevsim x Oda Tipi x Misafir Türü Gelir Küpü
-- =====================================================================
\echo '=== R2: GROUPING SETS (Mevsim x Oda Tipi x Misafir Turu) ==='
SELECT
    COALESCE(dt.mevsim, 'TUM MEVSIMLER') AS mevsim,
    COALESCE(dto.oda_tipi_adi, 'TUM ODA TIPLERI') AS oda_tipi,
    COALESCE(dm.misafir_turu, 'TUM MISAFIRLER') AS misafir_turu,
    COUNT(*) AS konaklama_adedi,
    ROUND(AVG(f.toplam_gelir), 2) AS ort_gelir,
    SUM(f.toplam_gelir) AS toplam_gelir
FROM dw.f_konaklama_geliri f
JOIN dw.d_tarih dt ON dt.tarih_id = f.tarih_id
JOIN dw.d_tesis_oda dto ON dto.tesis_id = f.tesis_id AND dto.oda_no = f.oda_no
JOIN dw.d_misafir dm ON dm.misafir_id = f.misafir_id
WHERE f.oda_durumu = 'AKTIF'
GROUP BY GROUPING SETS (
    (dt.mevsim, dto.oda_tipi_adi),
    (dto.oda_tipi_adi, dm.misafir_turu),
    (dt.mevsim),
    ()
)
ORDER BY GROUPING(dt.mevsim, dto.oda_tipi_adi, dm.misafir_turu), toplam_gelir DESC
LIMIT 15;

-- =====================================================================
-- R3: Hareketli Ortalama — Aylık Gelir ve 3 Aylık Hareketli Ortalama
-- =====================================================================
\echo '=== R3: 3 Aylik Hareketli Ortalama ==='
WITH aylik AS (
    SELECT
        dt.yil,
        dt.ay,
        MIN(dt.ay_adi) AS ay_adi,
        SUM(f.gece_sayisi) AS oda_gece,
        SUM(f.toplam_gelir) AS aylik_gelir
    FROM dw.f_konaklama_geliri f
    JOIN dw.d_tarih dt ON dt.tarih_id = f.tarih_id
    WHERE f.oda_durumu = 'AKTIF'
    GROUP BY dt.yil, dt.ay
)
SELECT
    yil,
    ay,
    ay_adi,
    oda_gece,
    aylik_gelir,
    ROUND(
        AVG(aylik_gelir) OVER (
            ORDER BY yil, ay
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ),
        2
    ) AS hareketli_ort_3ay
FROM aylik
ORDER BY yil, ay
LIMIT 15;

-- =====================================================================
-- R4: Yüzdelikler (percentile_cont P50/P75/P90 + NTILE(4) Çeyreklik)
-- =====================================================================
\echo '=== R4a: Oda Tipi Bazinda Medyan (P50), P75 ve P90 Yuzdelikleri ==='
SELECT
    dto.oda_tipi_adi,
    COUNT(*) AS n,
    ROUND(AVG(f.toplam_gelir), 2) AS ortalama,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY f.toplam_gelir)::numeric, 2) AS medyan_p50,
    ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY f.toplam_gelir)::numeric, 2) AS p75,
    ROUND(PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY f.toplam_gelir)::numeric, 2) AS p90
FROM dw.f_konaklama_geliri f
JOIN dw.d_tesis_oda dto ON dto.tesis_id = f.tesis_id AND dto.oda_no = f.oda_no
WHERE f.oda_durumu = 'AKTIF'
GROUP BY dto.oda_tipi_adi
ORDER BY medyan_p50 DESC;

\echo '=== R4b: Tesislerin Gelir Ceyreklik Dagilimi (NTILE 4) ==='
WITH tesis_ozet AS (
    SELECT
        dto.tesis_adi,
        dto.il,
        SUM(f.toplam_gelir) AS toplam_gelir
    FROM dw.f_konaklama_geliri f
    JOIN dw.d_tesis_oda dto ON dto.tesis_id = f.tesis_id AND dto.oda_no = f.oda_no
    WHERE f.oda_durumu = 'AKTIF'
    GROUP BY dto.tesis_adi, dto.il
)
SELECT
    tesis_adi,
    il,
    toplam_gelir,
    NTILE(4) OVER (ORDER BY toplam_gelir DESC) AS gelir_dilimi_1_en_yuksek
FROM tesis_ozet
ORDER BY toplam_gelir DESC
LIMIT 12;

-- =====================================================================
-- R5: Kohort / Tutma (Retention) Analizi — İlk Konaklama Çeyreğine Göre
-- =====================================================================
\echo '=== R5: Ceyreklik Misafir Kohort ve Tutma (Retention) Analizi ==='
WITH misafir_ceyrek AS (
    SELECT DISTINCT
        f.misafir_id,
        date_trunc('quarter', dm.ilk_giris_ayi)::date AS kohort_ceyrek,
        date_trunc('quarter', dt.tarih)::date AS aktivite_ceyrek
    FROM dw.f_konaklama_geliri f
    JOIN dw.d_misafir dm ON dm.misafir_id = f.misafir_id
    JOIN dw.d_tarih dt ON dt.tarih_id = f.tarih_id
    WHERE f.oda_durumu = 'AKTIF'
      AND dm.ilk_giris_ayi IS NOT NULL
),
kohort_sayim AS (
    SELECT
        kohort_ceyrek,
        ((EXTRACT(YEAR FROM aktivite_ceyrek) - EXTRACT(YEAR FROM kohort_ceyrek)) * 4
         + (EXTRACT(QUARTER FROM aktivite_ceyrek) - EXTRACT(QUARTER FROM kohort_ceyrek)))::integer AS ceyrek_farki,
        COUNT(DISTINCT misafir_id) AS aktif_misafir
    FROM misafir_ceyrek
    GROUP BY kohort_ceyrek, ceyrek_farki
)
SELECT
    to_char(kohort_ceyrek, 'YYYY-"Q"Q') AS kohort,
    ceyrek_farki,
    aktif_misafir,
    FIRST_VALUE(aktif_misafir) OVER (PARTITION BY kohort_ceyrek ORDER BY ceyrek_farki) AS kohort_boyutu,
    ROUND(
        100.0 * aktif_misafir
        / FIRST_VALUE(aktif_misafir) OVER (PARTITION BY kohort_ceyrek ORDER BY ceyrek_farki),
        1
    ) AS tutma_orani_yuzde
FROM kohort_sayim
WHERE ceyrek_farki BETWEEN 0 AND 4
ORDER BY kohort_ceyrek, ceyrek_farki
LIMIT 15;

-- =====================================================================
-- R6: Dönem Karşılaştırması (LAG) — Yıl-Üzeri-Yıl (2025 vs 2026) Aynı Ay Kıyaslaması
-- =====================================================================
\echo '=== R6: Donem Karsilastirmasi (LAG — 2025 vs 2026 Ayni Ay YoY) ==='
WITH ay_yil AS (
    SELECT
        dt.ay,
        MIN(dt.ay_adi) AS ay_adi,
        dt.yil,
        SUM(f.gece_sayisi) AS oda_gece,
        SUM(f.toplam_gelir) AS toplam_gelir
    FROM dw.f_konaklama_geliri f
    JOIN dw.d_tarih dt ON dt.tarih_id = f.tarih_id
    WHERE f.oda_durumu = 'AKTIF'
    GROUP BY dt.ay, dt.yil
),
karsilastirma AS (
    SELECT
        ay,
        ay_adi,
        yil,
        oda_gece,
        toplam_gelir,
        LAG(toplam_gelir) OVER (PARTITION BY ay ORDER BY yil) AS onceki_yil_gelir
    FROM ay_yil
)
SELECT
    ay,
    ay_adi,
    yil,
    oda_gece,
    toplam_gelir,
    onceki_yil_gelir,
    ROUND(100.0 * (toplam_gelir - onceki_yil_gelir) / NULLIF(onceki_yil_gelir, 0), 2) AS yoy_buyume_yuzde
FROM karsilastirma
WHERE yil = 2026
ORDER BY ay;

-- =====================================================================
-- R7: Grup İçi İlk N (ROW_NUMBER) — Her Mevsimde En Yüksek Gelirli İlk 3 Tesis
-- =====================================================================
\echo '=== R7: Her Mevsimde En Yuksek Gelirli Ilk 3 Tesis ==='
WITH mevsim_tesis AS (
    SELECT
        dt.mevsim,
        dto.tesis_adi,
        dto.il,
        SUM(f.gece_sayisi) AS oda_gece,
        SUM(f.toplam_gelir) AS toplam_gelir
    FROM dw.f_konaklama_geliri f
    JOIN dw.d_tarih dt ON dt.tarih_id = f.tarih_id
    JOIN dw.d_tesis_oda dto ON dto.tesis_id = f.tesis_id AND dto.oda_no = f.oda_no
    WHERE f.oda_durumu = 'AKTIF'
    GROUP BY dt.mevsim, dto.tesis_adi, dto.il
),
sirali AS (
    SELECT
        mevsim,
        ROW_NUMBER() OVER (PARTITION BY mevsim ORDER BY toplam_gelir DESC) AS sira,
        tesis_adi,
        il,
        oda_gece,
        toplam_gelir
    FROM mevsim_tesis
)
SELECT mevsim, sira, tesis_adi, il, oda_gece, toplam_gelir
FROM sirali
WHERE sira <= 3
ORDER BY mevsim, sira;

-- =====================================================================
-- R8: İptal Oranı, Ceza Geliri ve Somutlaştırılmış Görünüm Paneli Özeti
-- =====================================================================
\echo '=== R8a: Misafir Turu ve Tesis Turu Bazinda Iptal & Ceza Analizi ==='
SELECT
    dm.misafir_turu,
    dto.tesis_turu,
    COUNT(*) AS toplam_kayit,
    COUNT(*) FILTER (WHERE f.oda_durumu = 'IPTAL') AS iptal_sayisi,
    ROUND(100.0 * COUNT(*) FILTER (WHERE f.oda_durumu = 'IPTAL') / COUNT(*), 2) AS iptal_orani_yuzde,
    SUM(f.ceza_tutari) AS toplam_ceza_geliri,
    SUM(f.toplam_gelir) AS net_toplam_gelir
FROM dw.f_konaklama_geliri f
JOIN dw.d_misafir dm ON dm.misafir_id = f.misafir_id
JOIN dw.d_tesis_oda dto ON dto.tesis_id = f.tesis_id AND dto.oda_no = f.oda_no
GROUP BY dm.misafir_turu, dto.tesis_turu
ORDER BY iptal_orani_yuzde DESC;

\echo '=== R8b: Somutlastirilmis Gorunum (dw.mv_aylik_il_ozet) Panel Sorgusu ==='
SELECT yil, il, SUM(aktif_rezervasyon) AS aktif_rez, SUM(iptal_rezervasyon) AS iptal_rez,
       SUM(toplam_oda_gece) AS oda_gece, SUM(toplam_gelir) AS toplam_gelir
FROM dw.mv_aylik_il_ozet
GROUP BY yil, il
ORDER BY yil DESC, toplam_gelir DESC
LIMIT 10;

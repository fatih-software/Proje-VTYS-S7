-- YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu
-- V4__gorunumler.sql: Görünümler ve Somutlaştırılmış Görünüm (Ç8)
-- Hazırlayan: Üye 2 (Fatih Ulupınar)

-- 1. Güncellenebilir Görünüm (WITH CHECK OPTION)
-- Yalnızca aktif rezervasyonları (BEKLEMEDE, ONAYLI, GIRIS_YAPILDI) gösterir;
-- bu görünüm üzerinden durumu IPTAL veya CIKIS_YAPILDI olarak değiştirmeyi engeller.
CREATE OR REPLACE VIEW vw_aktif_rezervasyonlar AS
SELECT
    rezervasyon_id,
    rezervasyon_kodu,
    misafir_id,
    personel_id,
    ana_rezervasyon_id,
    durum,
    olusturma_zamani,
    notlar
FROM rezervasyon
WHERE durum IN ('BEKLEMEDE', 'ONAYLI', 'GIRIS_YAPILDI')
WITH CHECK OPTION;

-- 2. Rezervasyon ve Fatura Özet Görünümü (Raporlama)
CREATE OR REPLACE VIEW vw_rezervasyon_ozet AS
SELECT
    r.rezervasyon_id,
    r.rezervasyon_kodu,
    r.durum AS rezervasyon_durumu,
    r.ana_rezervasyon_id,
    m.misafir_id,
    m.misafir_turu,
    COALESCE(bm.ad || ' ' || bm.soyad, ac.unvan) AS misafir_adi,
    t.tesis_id,
    t.ad AS tesis_adi,
    t.il AS tesis_ili,
    ro.oda_no,
    ot.ad AS oda_tipi,
    ro.giris_tarihi,
    ro.cikis_tarihi,
    (ro.cikis_tarihi - ro.giris_tarihi) AS gece_sayisi,
    ro.konaklama_tutari,
    COALESCE(f.genel_toplam, 0.00) AS fatura_toplam,
    COALESCE(od.odenen_toplam, 0.00) AS odenen_toplam,
    COALESCE(f.genel_toplam, 0.00) - COALESCE(od.odenen_toplam, 0.00) AS kalan_bakiye,
    f.durum AS fatura_durumu
FROM rezervasyon r
JOIN misafir m ON m.misafir_id = r.misafir_id
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
LEFT JOIN acente ac ON ac.misafir_id = m.misafir_id
LEFT JOIN rezervasyon_odasi ro ON ro.rezervasyon_id = r.rezervasyon_id
LEFT JOIN oda o ON o.tesis_id = ro.tesis_id AND o.oda_no = ro.oda_no
LEFT JOIN oda_tipi ot ON ot.oda_tipi_id = o.oda_tipi_id
LEFT JOIN tesis t ON t.tesis_id = o.tesis_id
LEFT JOIN fatura f ON f.rezervasyon_id = r.rezervasyon_id
LEFT JOIN (
    SELECT fatura_id, SUM(tutar) AS odenen_toplam
    FROM odeme
    GROUP BY fatura_id
) od ON od.fatura_id = f.fatura_id;

-- 3. Somutlaştırılmış Görünüm (MATERIALIZED VIEW): Tesis Aylık Doluluk ve Gelir Özeti
-- Yenileme yöntemi: sp_mv_doluluk_yenile() prosedürü ile CONCURRENTLY yenilenir.
CREATE MATERIALIZED VIEW mv_tesis_aylik_doluluk AS
SELECT
    t.tesis_id,
    t.ad AS tesis_adi,
    t.il,
    date_trunc('month', ro.giris_tarihi)::date AS ay,
    COUNT(DISTINCT ro.rezervasyon_id) AS rezervasyon_sayisi,
    SUM(ro.cikis_tarihi - ro.giris_tarihi) AS toplam_oda_gece,
    SUM(ro.konaklama_tutari) AS toplam_konaklama_geliri
FROM tesis t
JOIN rezervasyon_odasi ro ON ro.tesis_id = t.tesis_id
WHERE ro.durum = 'AKTIF'
GROUP BY t.tesis_id, t.ad, t.il, date_trunc('month', ro.giris_tarihi)::date
WITH DATA;

CREATE UNIQUE INDEX uq_mv_tesis_aylik_doluluk
    ON mv_tesis_aylik_doluluk (tesis_id, ay);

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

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

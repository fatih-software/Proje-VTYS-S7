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

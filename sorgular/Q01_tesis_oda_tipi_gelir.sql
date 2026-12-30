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

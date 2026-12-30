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

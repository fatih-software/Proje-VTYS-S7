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

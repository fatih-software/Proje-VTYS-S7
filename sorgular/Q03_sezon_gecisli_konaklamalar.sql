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

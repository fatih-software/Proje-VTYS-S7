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

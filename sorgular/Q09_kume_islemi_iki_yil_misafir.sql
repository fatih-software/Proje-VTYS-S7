-- Q09: Küme İşlemi (INTERSECT)
-- İş sorusu: Hem 2025 hem de 2026 yılında iptal edilmemiş rezervasyon yapmış sadık misafirler kimlerdir?
-- ER yolu: misafir --(EER)--> bireysel_misafir / acente, misafir --(1:N)--> rezervasyon --(1:N)--> rezervasyon_odasi

WITH iki_yilda_gelen AS (
    SELECT r.misafir_id
    FROM rezervasyon r
    JOIN rezervasyon_odasi ro ON ro.rezervasyon_id = r.rezervasyon_id
    WHERE r.durum <> 'IPTAL'
      AND ro.durum = 'AKTIF'
      AND ro.giris_tarihi BETWEEN DATE '2025-01-01' AND DATE '2025-12-31'
    INTERSECT
    SELECT r.misafir_id
    FROM rezervasyon r
    JOIN rezervasyon_odasi ro ON ro.rezervasyon_id = r.rezervasyon_id
    WHERE r.durum <> 'IPTAL'
      AND ro.durum = 'AKTIF'
      AND ro.giris_tarihi BETWEEN DATE '2026-01-01' AND DATE '2026-12-31'
)
SELECT
    m.misafir_id,
    m.misafir_turu,
    COALESCE(bm.ad || ' ' || bm.soyad, a.unvan) AS misafir_adi,
    m.ulke,
    COUNT(r.rezervasyon_id) AS toplam_aktif_rezervasyon
FROM iki_yilda_gelen iyg
JOIN misafir m ON m.misafir_id = iyg.misafir_id
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
LEFT JOIN acente a ON a.misafir_id = m.misafir_id
JOIN rezervasyon r ON r.misafir_id = m.misafir_id AND r.durum <> 'IPTAL'
GROUP BY m.misafir_id, m.misafir_turu, bm.ad, bm.soyad, a.unvan, m.ulke
ORDER BY toplam_aktif_rezervasyon DESC, m.misafir_id
LIMIT 10;

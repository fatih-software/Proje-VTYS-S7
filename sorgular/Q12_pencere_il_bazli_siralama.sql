-- Q12: Pencere Fonksiyonu 1/3 — Sıralama (DENSE_RANK)
-- İş sorusu: Her il içinde tesislerin toplam konaklama gelirine göre sıralaması
--            ve il toplamındaki gelir payı (%) nedir?
-- ER yolu: tesis --(1:N)--> rezervasyon_odasi

WITH tesis_gelir AS (
    SELECT
        t.tesis_id,
        t.il,
        t.ad AS tesis_adi,
        COUNT(ro.rezervasyon_odasi_id) AS aktif_konaklama,
        SUM(ro.konaklama_tutari) AS toplam_gelir
    FROM tesis t
    JOIN rezervasyon_odasi ro ON ro.tesis_id = t.tesis_id
    WHERE ro.durum = 'AKTIF'
    GROUP BY t.tesis_id, t.il, t.ad
)
SELECT
    il,
    DENSE_RANK() OVER (PARTITION BY il ORDER BY toplam_gelir DESC) AS il_ici_sira,
    tesis_adi,
    aktif_konaklama,
    toplam_gelir,
    ROUND(
        100.0 * toplam_gelir / SUM(toplam_gelir) OVER (PARTITION BY il),
        2
    ) AS il_gelir_payi_yuzde
FROM tesis_gelir
ORDER BY il, il_ici_sira
LIMIT 10;

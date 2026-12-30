-- Q13: Pencere Fonksiyonu 2/3 — Dönem Karşılaştırması (LAG)
-- İş sorusu: Aylık toplam konaklama geliri bir önceki aya göre nasıl değişmektedir
--            (aylık fark ve büyüme yüzdesi)?
-- ER yolu: rezervasyon_odasi

WITH aylik AS (
    SELECT
        date_trunc('month', giris_tarihi)::date AS ay,
        COUNT(*) AS rezervasyon_adedi,
        SUM(konaklama_tutari) AS aylik_gelir
    FROM rezervasyon_odasi
    WHERE durum = 'AKTIF'
    GROUP BY date_trunc('month', giris_tarihi)::date
)
SELECT
    ay,
    rezervasyon_adedi,
    aylik_gelir,
    LAG(aylik_gelir) OVER (ORDER BY ay) AS onceki_ay_gelir,
    aylik_gelir - LAG(aylik_gelir) OVER (ORDER BY ay) AS aylik_fark,
    ROUND(
        100.0 * (aylik_gelir - LAG(aylik_gelir) OVER (ORDER BY ay))
        / NULLIF(LAG(aylik_gelir) OVER (ORDER BY ay), 0),
        2
    ) AS degisim_yuzde
FROM aylik
ORDER BY ay
LIMIT 10;

-- Q14: Pencere Fonksiyonu 3/3 — Birikimli Toplam (SUM() OVER)
-- İş sorusu: 2026 yılı boyunca aylık tahsilat tutarları ve yıl başından ilgili aya kadar
--            birikimli (kümülatif) tahsilat toplamı nedir?
-- ER yolu: odeme

WITH aylik_odeme AS (
    SELECT
        date_trunc('month', odeme_zamani AT TIME ZONE 'Europe/Istanbul')::date AS ay,
        COUNT(*) AS odeme_sayisi,
        SUM(tutar) AS aylik_tahsilat
    FROM odeme
    WHERE odeme_zamani >= TIMESTAMPTZ '2026-01-01 00:00:00+03'
      AND odeme_zamani <  TIMESTAMPTZ '2027-01-01 00:00:00+03'
    GROUP BY date_trunc('month', odeme_zamani AT TIME ZONE 'Europe/Istanbul')::date
)
SELECT
    ay,
    odeme_sayisi,
    aylik_tahsilat,
    SUM(aylik_tahsilat) OVER (
        ORDER BY ay
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS birikimli_tahsilat
FROM aylik_odeme
ORDER BY ay
LIMIT 10;

-- Q11: Özyinelemeli Sorgu (WITH RECURSIVE — Öz-ilişki üzerinde)
-- İş sorusu: Grup rezervasyonlarının kök ana rezervasyondan başlayarak tüm alt ve alt-alt
--            rezervasyon hiyerarşisi (düzey ve izlenen yol) nedir?
-- ER yolu: rezervasyon --(öz-ilişki 1:N)--> rezervasyon --(N:1)--> misafir --(EER)--> acente

WITH RECURSIVE grup_agaci AS (
    -- Kök ana rezervasyonlar (en az bir alt rezervasyonu olanlar)
    SELECT
        r.rezervasyon_id AS kok_rezervasyon_id,
        r.rezervasyon_id,
        r.rezervasyon_kodu,
        r.ana_rezervasyon_id,
        r.misafir_id,
        r.durum,
        1 AS duzey,
        r.rezervasyon_kodu::text AS hiyerarsi_yolu
    FROM rezervasyon r
    WHERE r.ana_rezervasyon_id IS NULL
      AND EXISTS (
          SELECT 1 FROM rezervasyon alt WHERE alt.ana_rezervasyon_id = r.rezervasyon_id
      )

    UNION ALL

    SELECT
        g.kok_rezervasyon_id,
        c.rezervasyon_id,
        c.rezervasyon_kodu,
        c.ana_rezervasyon_id,
        c.misafir_id,
        c.durum,
        g.duzey + 1 AS duzey,
        g.hiyerarsi_yolu || ' -> ' || c.rezervasyon_kodu
    FROM rezervasyon c
    JOIN grup_agaci g ON c.ana_rezervasyon_id = g.rezervasyon_id
)
SELECT
    ga.kok_rezervasyon_id,
    ga.duzey,
    ga.rezervasyon_kodu,
    ga.durum,
    COALESCE(a.unvan, bm.ad || ' ' || bm.soyad) AS misafir_adi,
    ga.hiyerarsi_yolu
FROM grup_agaci ga
JOIN misafir m ON m.misafir_id = ga.misafir_id
LEFT JOIN acente a ON a.misafir_id = m.misafir_id
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
ORDER BY ga.kok_rezervasyon_id, ga.duzey, ga.rezervasyon_id
LIMIT 10;

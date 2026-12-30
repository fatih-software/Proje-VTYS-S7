-- Q07: GROUP BY + HAVING (2/2)
-- İş sorusu: En az 8 iptal edilmemiş rezervasyon yapan en sadık misafirler kimlerdir
--            ve toplam fatura tutarları ne kadardır?
-- ER yolu: misafir --(EER)--> bireysel_misafir / acente, misafir --(1:N)--> rezervasyon --(1:1)--> fatura

SELECT
    m.misafir_id,
    m.misafir_turu,
    COALESCE(bm.ad || ' ' || bm.soyad, a.unvan) AS misafir_adi,
    COUNT(r.rezervasyon_id) AS rezervasyon_sayisi,
    COALESCE(SUM(f.genel_toplam), 0.00) AS toplam_fatura_tutari
FROM misafir m
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
LEFT JOIN acente a ON a.misafir_id = m.misafir_id
JOIN rezervasyon r ON r.misafir_id = m.misafir_id
LEFT JOIN fatura f ON f.rezervasyon_id = r.rezervasyon_id
WHERE r.durum <> 'IPTAL'
GROUP BY m.misafir_id, m.misafir_turu, bm.ad, bm.soyad, a.unvan
HAVING COUNT(r.rezervasyon_id) >= 8
ORDER BY rezervasyon_sayisi DESC, toplam_fatura_tutari DESC
LIMIT 10;

-- Q02: 3+ Tablo Birleştirme (2/3)
-- İş sorusu: Acentelerin oluşturduğu faturaların toplam tutarı, tahsil edilen toplam ödeme
--            ve kalan açık bakiye tutarları nedir?
-- ER yolu: acente --(EER)--> misafir --(1:N)--> rezervasyon --(1:1)--> fatura --(1:N)--> odeme

SELECT
    a.unvan AS acente_unvani,
    a.tursab_belge_no,
    a.komisyon_orani,
    COUNT(DISTINCT f.fatura_id) AS fatura_sayisi,
    SUM(f.genel_toplam) AS toplam_faturalanan,
    COALESCE(SUM(od.odenen), 0.00) AS toplam_tahsilat,
    SUM(f.genel_toplam) - COALESCE(SUM(od.odenen), 0.00) AS kalan_bakiye
FROM acente a
JOIN misafir m ON m.misafir_id = a.misafir_id
JOIN rezervasyon r ON r.misafir_id = m.misafir_id
JOIN fatura f ON f.rezervasyon_id = r.rezervasyon_id
LEFT JOIN (
    SELECT fatura_id, SUM(tutar) AS odenen
    FROM odeme
    GROUP BY fatura_id
) od ON od.fatura_id = f.fatura_id
GROUP BY a.misafir_id, a.unvan, a.tursab_belge_no, a.komisyon_orani
ORDER BY toplam_faturalanan DESC
LIMIT 10;

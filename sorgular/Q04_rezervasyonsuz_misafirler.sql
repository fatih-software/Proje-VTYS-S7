-- Q04: Anti-Join (NOT EXISTS) (1/2)
-- İş sorusu: Sisteme kayıtlı olup bugüne kadar hiç rezervasyon yapmamış misafirler kimlerdir?
--            (NOT IN yerine NULL-güvenli NOT EXISTS kullanılmıştır.)
-- ER yolu: misafir --(EER)--> bireysel_misafir / acente, misafir --(1:N)--> rezervasyon (anti-join)

SELECT
    m.misafir_id,
    m.misafir_turu,
    COALESCE(bm.ad || ' ' || bm.soyad, a.unvan) AS misafir_adi,
    m.eposta,
    m.ulke,
    m.kayit_zamani::date AS kayit_tarihi
FROM misafir m
LEFT JOIN bireysel_misafir bm ON bm.misafir_id = m.misafir_id
LEFT JOIN acente a ON a.misafir_id = m.misafir_id
WHERE NOT EXISTS (
    SELECT 1
    FROM rezervasyon r
    WHERE r.misafir_id = m.misafir_id
)
ORDER BY m.misafir_id
LIMIT 10;

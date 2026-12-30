-- Modül M5 — Artımlı MERGE ETL Doğrulama Senaryosu
-- Amaç: OLTP tarafında yeni bir rezervasyon eklendiğinde ve var olan biri iptal edildiğinde
--       dw.sp_m5_artimli_yukle() prosedürünün yalnızca değişen/yeni kayıtları işlediğini göstermek.
-- Not: Veriyi kirletmemek için BEGIN ... ROLLBACK içinde çalışır.

\set ON_ERROR_STOP on
BEGIN;

SELECT COUNT(*) AS etl_oncesi_olgu_sayisi FROM dw.f_konaklama_geliri;

-- 1) Yeni bir rezervasyon ekle (Tesis 20 Oda 101)
DO $$
DECLARE
    v_r_id INTEGER;
    v_f_id INTEGER;
BEGIN
    CALL sp_yeni_rezervasyon_olustur(
        'M5-ETL-TEST-01', 1, 39, 20, '101',
        DATE '2026-12-01', DATE '2026-12-04', 2, 0, 0, NULL, 1,
        v_r_id, v_f_id
    );
    RAISE NOTICE 'Yeni OLTP rezervasyonu eklendi: rezervasyon_id=%', v_r_id;
END $$;

-- 2) Artımlı MERGE ETL çalıştır
CALL dw.sp_m5_artimli_yukle();

SELECT COUNT(*) AS etl_sonrasi_olgu_sayisi FROM dw.f_konaklama_geliri;

-- Yeni satırın dw.f_konaklama_geliri içine girdiğini doğrula
SELECT
    f.rezervasyon_odasi_id,
    r.rezervasyon_kodu,
    dt.tarih AS giris_tarihi,
    dto.tesis_adi,
    f.oda_durumu,
    f.toplam_gelir
FROM dw.f_konaklama_geliri f
JOIN public.rezervasyon r ON r.rezervasyon_id = f.rezervasyon_id
JOIN dw.d_tarih dt ON dt.tarih_id = f.tarih_id
JOIN dw.d_tesis_oda dto ON dto.tesis_id = f.tesis_id AND dto.oda_no = f.oda_no
WHERE r.rezervasyon_kodu = 'M5-ETL-TEST-01';

-- 3) Aynı rezervasyonu geç iptal et (<=72 saat -> ilk gece cezası) ve tekrar MERGE çalıştır
DO $$
DECLARE
    v_r_id INTEGER;
BEGIN
    SELECT rezervasyon_id INTO v_r_id FROM public.rezervasyon WHERE rezervasyon_kodu = 'M5-ETL-TEST-01';
    CALL sp_rezervasyon_iptal_et(v_r_id, TIMESTAMPTZ '2026-11-30 12:00:00+03');
END $$;

CALL dw.sp_m5_artimli_yukle();

-- Güncellemenin (WHEN MATCHED) yeni satır açmadan aynı satırı IPTAL + ceza tutarıyla güncellediğini doğrula
SELECT
    f.rezervasyon_odasi_id,
    r.rezervasyon_kodu,
    f.rezervasyon_durumu,
    f.oda_durumu,
    f.konaklama_tutari,
    f.ceza_tutari,
    f.toplam_gelir
FROM dw.f_konaklama_geliri f
JOIN public.rezervasyon r ON r.rezervasyon_id = f.rezervasyon_id
WHERE r.rezervasyon_kodu = 'M5-ETL-TEST-01';

ROLLBACK;

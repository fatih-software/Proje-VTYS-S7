-- YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu
-- tests/kural_testleri.sql: Kendi Kendini Denetleyen İş Kuralı ve İşlem Testleri (Ç9)
-- Hazırlayan: Üye 2 (Fatih Ulupınar)
-- Çalıştırma: psql -U postgres -d proje_s7 -v ON_ERROR_STOP=1 -f tests/kural_testleri.sql
-- Not: Tüm testler tek bir transaction içinde çalışır ve sonunda ROLLBACK yapılır.

\set ON_ERROR_STOP on

BEGIN;

-- =====================================================================
-- T-01: İK-01 — Oda-gece çakışması (çıkış günü sonraki girişe açıktır)
-- =====================================================================
DO $$
DECLARE
    v_r1 INTEGER;
    v_r2 INTEGER;
BEGIN
    -- T-01a (olumlu): Tesis 20 Oda 101 için arka arkaya iki rezervasyon (10-15 ve 15-18 Temmuz 2026)
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-01A-1', 1, 'ONAYLI') RETURNING rezervasyon_id INTO v_r1;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r1, 20, '101', DATE '2026-07-10', DATE '2026-07-15', 2, 0, 0, 0, 'AKTIF');

    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-01A-2', 2, 'ONAYLI') RETURNING rezervasyon_id INTO v_r2;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r2, 20, '101', DATE '2026-07-15', DATE '2026-07-18', 2, 0, 0, 0, 'AKTIF');

    RAISE NOTICE 'T-01a (olumlu) geçti: Çıkış günü sonraki girişe açık.';
END $$;

DO $$
DECLARE
    v_r3 INTEGER;
BEGIN
    -- T-01b (olumsuz): 12-16 Temmuz 2026 aralığı 10-15 ile çakışır -> exclusion_violation beklenir
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-01B', 3, 'ONAYLI') RETURNING rezervasyon_id INTO v_r3;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r3, 20, '101', DATE '2026-07-12', DATE '2026-07-16', 1, 0, 0, 0, 'AKTIF');

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-01b BAŞARISIZ: Çakışan oda rezervasyonu kabul edildi.';
EXCEPTION
    WHEN exclusion_violation THEN
        RAISE NOTICE 'T-01b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-02: İK-02 — Aynı oda tipi için sezon fiyat dönemleri çakışamaz
-- =====================================================================
DO $$
DECLARE
    v_s_id INTEGER;
BEGIN
    -- T-02a (olumlu): 2027 yılı için yeni çakışmasız sezon ve fiyat tanımı
    INSERT INTO sezon (tesis_id, ad, baslangic_tarihi, bitis_tarihi)
    VALUES (20, '2027 Test Kış', DATE '2027-01-01', DATE '2027-03-31')
    RETURNING sezon_id INTO v_s_id;

    INSERT INTO sezon_fiyati (oda_tipi_id, sezon_id, baslangic_tarihi, bitis_tarihi, gecelik_fiyat)
    VALUES (58, v_s_id, DATE '2027-01-01', DATE '2027-03-31', 2000.00);

    RAISE NOTICE 'T-02a (olumlu) geçti: Çakışmasız sezon fiyatı eklendi.';
END $$;

DO $$
DECLARE
    v_s_id INTEGER;
BEGIN
    -- T-02b (olumsuz): 2027-03-15 .. 2027-06-01 aralığı 2027-01-01..2027-03-31 ile çakışır
    INSERT INTO sezon (tesis_id, ad, baslangic_tarihi, bitis_tarihi)
    VALUES (20, '2027 Çakışan Bahar', DATE '2027-03-15', DATE '2027-06-01')
    RETURNING sezon_id INTO v_s_id;

    INSERT INTO sezon_fiyati (oda_tipi_id, sezon_id, baslangic_tarihi, bitis_tarihi, gecelik_fiyat)
    VALUES (58, v_s_id, DATE '2027-03-15', DATE '2027-06-01', 2500.00);

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-02b BAŞARISIZ: Çakışan sezon fiyatı kabul edildi.';
EXCEPTION
    WHEN exclusion_violation THEN
        RAISE NOTICE 'T-02b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-03 & T-05: İK-03 (Gece bazlı sezon fiyatı) & İK-05 (Çocuk tarifesi)
-- =====================================================================
DO $$
DECLARE
    v_r_id       INTEGER;
    v_tutar      NUMERIC(12,2);
    v_beklenen   NUMERIC(12,2);
    v_f_kis      NUMERIC(12,2);
    v_f_yaz      NUMERIC(12,2);
BEGIN
    -- T-03a & T-05a (olumlu): Sezon geçişi (2026-04-30 Kış + 2026-05-01 Yaz), 2 yetişkin + 1 (0-6) + 1 (7-12)
    -- Tesis 20 Oda 201 (Aile Odası, kapasite 4, oda_tipi_id=59)
    SELECT gecelik_fiyat INTO v_f_kis FROM sezon_fiyati WHERE oda_tipi_id = 59 AND DATE '2026-04-30' BETWEEN baslangic_tarihi AND bitis_tarihi;
    SELECT gecelik_fiyat INTO v_f_yaz FROM sezon_fiyati WHERE oda_tipi_id = 59 AND DATE '2026-05-01' BETWEEN baslangic_tarihi AND bitis_tarihi;
    -- Çarpan: 2 yetişkin + 0*(0-6) + 0.5*(7-12) = 2.5
    v_beklenen := ROUND(v_f_kis * 2.50, 2) + ROUND(v_f_yaz * 2.50, 2);

    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-03A', 4, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_id;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r_id, 20, '201', DATE '2026-04-30', DATE '2026-05-02', 2, 1, 1, 0, 'AKTIF')
    RETURNING konaklama_tutari INTO v_tutar;

    IF v_tutar <> v_beklenen THEN
        RAISE EXCEPTION USING ERRCODE = 'TF000',
            MESSAGE = format('T-03a/05a BAŞARISIZ: Beklenen=%s, Hesaplanan=%s', v_beklenen, v_tutar);
    END IF;

    RAISE NOTICE 'T-03a & T-05a (olumlu) geçti: Sezon geçişli + çocuk tarifeli tutar=%', v_tutar;
END $$;

DO $$
DECLARE
    v_r_id INTEGER;
BEGIN
    -- T-03b (olumsuz): 2028 yılı için sezon fiyatı yok -> IK003 beklenir
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-03B', 4, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_id;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r_id, 20, '201', DATE '2028-06-01', DATE '2028-06-03', 2, 0, 0, 0, 'AKTIF');

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-03b BAŞARISIZ: Sezon fiyatı olmayan tarihe rezervasyon kabul edildi.';
EXCEPTION
    WHEN SQLSTATE 'IK003' THEN
        RAISE NOTICE 'T-03b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-04: İK-04 — Oda kapasitesi aşımı ve en az 1 yetişkin
-- =====================================================================
DO $$
DECLARE
    v_r_id INTEGER;
BEGIN
    -- T-04b (olumsuz): Standart Oda (kapasite 2) için 3 kişi -> IK004 beklenir
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-04B', 5, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_id;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r_id, 20, '102', DATE '2026-08-01', DATE '2026-08-03', 2, 1, 0, 0, 'AKTIF');

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-04b BAŞARISIZ: Kapasiteyi aşan kişi sayısı kabul edildi.';
EXCEPTION
    WHEN SQLSTATE 'IK004' THEN
        RAISE NOTICE 'T-04b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-06: İK-06 — 72 saat iptal kuralı (ücretsiz vs ilk gece cezası)
-- =====================================================================
DO $$
DECLARE
    v_r_ucretsiz INTEGER;
    v_r_cezali   INTEGER;
    v_ceza1      NUMERIC(12,2);
    v_ceza2      NUMERIC(12,2);
    v_ilk_gece   NUMERIC(12,2);
BEGIN
    -- T-06a (olumlu - ücretsiz): Girişe 100 saat kala iptal -> ceza = 0
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-06A', 6, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_ucretsiz;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r_ucretsiz, 20, '103', DATE '2026-09-10', DATE '2026-09-13', 2, 0, 0, 0, 'AKTIF');

    CALL sp_rezervasyon_iptal_et(v_r_ucretsiz, TIMESTAMPTZ '2026-09-06 08:00:00+03');
    SELECT iptal_ceza_tutari INTO v_ceza1 FROM rezervasyon WHERE rezervasyon_id = v_r_ucretsiz;

    IF v_ceza1 <> 0.00 THEN
        RAISE EXCEPTION USING ERRCODE = 'TF000',
            MESSAGE = format('T-06a BAŞARISIZ: >72 saat iptalde ceza 0 olmalıydı, bulunan=%s', v_ceza1);
    END IF;

    -- T-06b (cezalı): Girişe 24 saat kala iptal -> ceza = ilk gece ücreti
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-06B', 6, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_cezali;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r_cezali, 20, '103', DATE '2026-09-10', DATE '2026-09-13', 2, 0, 0, 0, 'AKTIF');

    v_ilk_gece := fn_ilk_gece_ucreti_hesapla(v_r_cezali);
    CALL sp_rezervasyon_iptal_et(v_r_cezali, TIMESTAMPTZ '2026-09-09 14:00:00+03');
    SELECT iptal_ceza_tutari INTO v_ceza2 FROM rezervasyon WHERE rezervasyon_id = v_r_cezali;

    IF v_ceza2 <> v_ilk_gece OR v_ceza2 <= 0 THEN
        RAISE EXCEPTION USING ERRCODE = 'TF000',
            MESSAGE = format('T-06b BAŞARISIZ: <=72 saat iptalde ceza=%s, beklenen=%s', v_ceza2, v_ilk_gece);
    END IF;

    RAISE NOTICE 'T-06a & T-06b geçti: Ücretsiz ceza=%, Geç iptal cezası=%', v_ceza1, v_ceza2;
END $$;

-- =====================================================================
-- T-07: İK-07 — Ana rezervasyon iptal edilince alt rezervasyonlar da iptal olur
-- =====================================================================
DO $$
DECLARE
    v_ana  INTEGER;
    v_alt1 INTEGER;
    v_alt2 INTEGER;
    v_aktif_alt_sayisi INTEGER;
BEGIN
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-07-ANA', 121, 'ONAYLI') RETURNING rezervasyon_id INTO v_ana;

    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, ana_rezervasyon_id, durum)
    VALUES ('TEST-07-ALT1', 121, v_ana, 'ONAYLI') RETURNING rezervasyon_id INTO v_alt1;

    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, ana_rezervasyon_id, durum)
    VALUES ('TEST-07-ALT2', 121, v_alt1, 'ONAYLI') RETURNING rezervasyon_id INTO v_alt2;

    -- Ana rezervasyonu iptal et
    UPDATE rezervasyon SET durum = 'IPTAL', iptal_zamani = now() WHERE rezervasyon_id = v_ana;

    SELECT COUNT(*) INTO v_aktif_alt_sayisi
      FROM rezervasyon
     WHERE rezervasyon_id IN (v_alt1, v_alt2)
       AND durum <> 'IPTAL';

    IF v_aktif_alt_sayisi > 0 THEN
        RAISE EXCEPTION USING ERRCODE = 'TF000',
            MESSAGE = 'T-07 BAŞARISIZ: Ana rezervasyon iptal edilmesine rağmen alt rezervasyonlar iptal olmadı.';
    END IF;

    RAISE NOTICE 'T-07 geçti: Ana iptal tüm alt rezervasyonlara özyinelemeli yayıldı.';
END $$;

-- =====================================================================
-- T-08: İK-08 — Çıkış tarihi giriş tarihinden büyük olmalıdır
-- =====================================================================
DO $$
DECLARE
    v_r_id INTEGER;
BEGIN
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-08B', 7, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_id;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r_id, 20, '202', DATE '2026-08-10', DATE '2026-08-10', 1, 0, 0, 0, 'AKTIF');

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-08b BAŞARISIZ: Çıkış <= giriş kabul edildi.';
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'T-08b (olumsuz) geçti: %', SQLERRM;
    WHEN SQLSTATE '22023' THEN
        RAISE NOTICE 'T-08b (olumsuz) geçti (fonksiyon denetimi): %', SQLERRM;
END $$;

-- =====================================================================
-- T-09: İK-09 — Sezon bitiş tarihi başlangıç tarihinden küçük olamaz
-- =====================================================================
DO $$
BEGIN
    INSERT INTO sezon (tesis_id, ad, baslangic_tarihi, bitis_tarihi)
    VALUES (20, 'Hatalı Sezon', DATE '2027-08-10', DATE '2027-08-01');

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-09b BAŞARISIZ: Bitiş < başlangıç sezon kabul edildi.';
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'T-09b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-10: İK-10 — Grup rezervasyonunda döngü engelleme
-- =====================================================================
DO $$
DECLARE
    v_a INTEGER;
    v_b INTEGER;
BEGIN
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-10-A', 121, 'ONAYLI') RETURNING rezervasyon_id INTO v_a;

    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, ana_rezervasyon_id, durum)
    VALUES ('TEST-10-B', 121, v_a, 'ONAYLI') RETURNING rezervasyon_id INTO v_b;

    -- Döngü oluşturma denemesi: A'nın anasını B yap -> IK010 beklenir
    UPDATE rezervasyon SET ana_rezervasyon_id = v_b WHERE rezervasyon_id = v_a;

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-10b BAŞARISIZ: Grup rezervasyon döngüsü kabul edildi.';
EXCEPTION
    WHEN SQLSTATE 'IK010' THEN
        RAISE NOTICE 'T-10b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-11: İK-11 — Bakımdaki odaya rezervasyon atanamaz
-- =====================================================================
DO $$
DECLARE
    v_r_id INTEGER;
BEGIN
    -- Tesis 1 Oda 303 veri setinde BAKIMDA durumundadır
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-11B', 8, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_id;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r_id, 1, '303', DATE '2026-10-01', DATE '2026-10-03', 2, 0, 0, 0, 'AKTIF');

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-11b BAŞARISIZ: Bakımdaki odaya rezervasyon kabul edildi.';
EXCEPTION
    WHEN SQLSTATE 'IK011' THEN
        RAISE NOTICE 'T-11b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-12: İK-12 — EER ayrık uzmanlaşma kontrolü (bireysel vs acente)
-- =====================================================================
DO $$
DECLARE
    v_m_id INTEGER;
BEGIN
    -- BIREYSEL misafiri acente tablosuna ekleme denemesi -> IK012 beklenir
    INSERT INTO misafir (misafir_turu, eposta, ulke)
    VALUES ('BIREYSEL', 'test12@ornek.test', 'Türkiye') RETURNING misafir_id INTO v_m_id;

    INSERT INTO acente (misafir_id, unvan, vergi_no, tursab_belge_no, komisyon_orani)
    VALUES (v_m_id, 'Hatalı Acente', '9999999999', 'TRS-9999', 10.00);

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-12b BAŞARISIZ: Bireysel misafir acente tablosuna eklendi.';
EXCEPTION
    WHEN SQLSTATE 'IK012' THEN
        RAISE NOTICE 'T-12b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-13: İK-13 — Toplam ödeme fatura tutarını aşamaz
-- =====================================================================
DO $$
DECLARE
    v_r_id INTEGER;
    v_f_id INTEGER;
    v_top  NUMERIC(12,2);
BEGIN
    CALL sp_yeni_rezervasyon_olustur(
        'TEST-13', 9, 39, 20, '203',
        DATE '2026-11-01', DATE '2026-11-03', 2, 0, 0, NULL, 1,
        v_r_id, v_f_id
    );
    SELECT genel_toplam INTO v_top FROM fatura WHERE fatura_id = v_f_id;

    -- T-13a (olumlu): Kısmi ödeme
    INSERT INTO odeme (fatura_id, personel_id, tutar, yontem)
    VALUES (v_f_id, 39, ROUND(v_top / 2, 2), 'KREDI_KARTI');

    -- T-13b (olumsuz): Faturayı aşan ek ödeme -> IK013 beklenir
    BEGIN
        INSERT INTO odeme (fatura_id, personel_id, tutar, yontem)
        VALUES (v_f_id, 39, v_top, 'NAKIT');

        RAISE EXCEPTION USING ERRCODE = 'TF000',
            MESSAGE = 'T-13b BAŞARISIZ: Fatura tutarını aşan ödeme kabul edildi.';
    EXCEPTION
        WHEN SQLSTATE 'IK013' THEN
            RAISE NOTICE 'T-13a & T-13b geçti: %', SQLERRM;
    END;
END $$;

-- =====================================================================
-- T-14: İK-14 — Ek hizmet, rezervasyonun yapıldığı tesise ait olmalıdır
-- =====================================================================
DO $$
DECLARE
    v_r_id INTEGER;
BEGIN
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-14B', 10, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_id;

    -- Tesis 20'de oda rezerve et
    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r_id, 20, '301', DATE '2026-11-05', DATE '2026-11-07', 2, 0, 0, 0, 'AKTIF');

    -- Tesis 1'e ait hizmet_id=1'i eklemeye çalış -> IK014 beklenir
    INSERT INTO rezervasyon_hizmet (rezervasyon_id, hizmet_id, adet, birim_fiyat, toplam_tutar)
    VALUES (v_r_id, 1, 1, 350.00, 0);

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-14b BAŞARISIZ: Farklı tesise ait ek hizmet kabul edildi.';
EXCEPTION
    WHEN SQLSTATE 'IK014' THEN
        RAISE NOTICE 'T-14b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-15: İK-15 — Denetim izi tetikleyicisi JSONB kaydı oluşturur
-- =====================================================================
DO $$
DECLARE
    v_r_id   INTEGER;
    v_sayac  INTEGER;
BEGIN
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-15A', 11, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_id;

    SELECT COUNT(*) INTO v_sayac
      FROM denetim_gunlugu
     WHERE tablo_adi = 'rezervasyon'
       AND islem_turu = 'INSERT'
       AND kayit_id = v_r_id::text;

    IF v_sayac < 1 THEN
        RAISE EXCEPTION USING ERRCODE = 'TF000',
            MESSAGE = 'T-15a BAŞARISIZ: Denetim günlüğüne kayıt yazılmadı.';
    END IF;

    RAISE NOTICE 'T-15a geçti: Denetim günlüğüne JSONB kaydı yazıldı.';
END $$;

-- =====================================================================
-- T-16: İK-16 — İptal edilmiş rezervasyona yeni oda eklenemez
-- =====================================================================
DO $$
DECLARE
    v_r_id INTEGER;
BEGIN
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum, iptal_zamani)
    VALUES ('TEST-16B', 12, 'IPTAL', now()) RETURNING rezervasyon_id INTO v_r_id;

    INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)
    VALUES (v_r_id, 20, '302', DATE '2026-11-10', DATE '2026-11-12', 2, 0, 0, 0, 'AKTIF');

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-16b BAŞARISIZ: İptal edilmiş rezervasyona oda eklendi.';
EXCEPTION
    WHEN SQLSTATE 'IK016' THEN
        RAISE NOTICE 'T-16b (olumsuz) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-17 (Ç8): WITH CHECK OPTION görünüm denetimi
-- =====================================================================
DO $$
DECLARE
    v_r_id INTEGER;
BEGIN
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
    VALUES ('TEST-VIEW', 13, 'ONAYLI') RETURNING rezervasyon_id INTO v_r_id;

    -- vw_aktif_rezervasyonlar üzerinden durumu IPTAL yapmaya çalış -> with_check_option_violation beklenir
    UPDATE vw_aktif_rezervasyonlar
       SET durum = 'IPTAL'
     WHERE rezervasyon_id = v_r_id;

    RAISE EXCEPTION USING ERRCODE = 'TF000',
        MESSAGE = 'T-17 BAŞARISIZ: WITH CHECK OPTION görünümü ihlal edildi.';
EXCEPTION
    WHEN with_check_option_violation THEN
        RAISE NOTICE 'T-17 (WITH CHECK OPTION) geçti: %', SQLERRM;
END $$;

-- =====================================================================
-- T-18 (Ç9): Çok adımlı atomik işlem geri alma (SAVEPOINT / ROLLBACK) testi
-- =====================================================================
DO $$
DECLARE
    v_r_id INTEGER;
    v_f_id INTEGER;
    v_var  BOOLEAN;
BEGIN
    -- 3. adımda farklı tesise ait hizmet (hizmet_id=1, tesis=1; oda ise tesis=20) vererek hata üret
    BEGIN
        CALL sp_yeni_rezervasyon_olustur(
            'TEST-ATOMIC-FAIL', 14, 39, 20, '303',
            DATE '2026-11-15', DATE '2026-11-17', 2, 0, 0, 1, 1,
            v_r_id, v_f_id
        );
        RAISE EXCEPTION USING ERRCODE = 'TF000',
            MESSAGE = 'T-18 BAŞARISIZ: Hatalı çok adımlı işlem geri alınmadı.';
    EXCEPTION
        WHEN SQLSTATE 'IK014' THEN
            -- Alt blok geri alındı; rezervasyon başlığının da kalmadığını doğrula
            SELECT EXISTS (
                SELECT 1 FROM rezervasyon WHERE rezervasyon_kodu = 'TEST-ATOMIC-FAIL'
            ) INTO v_var;

            IF v_var THEN
                RAISE EXCEPTION USING ERRCODE = 'TF000',
                    MESSAGE = 'T-18 BAŞARISIZ: Atomiklik bozuldu, kısmi rezervasyon kaydı kaldı.';
            END IF;
            RAISE NOTICE 'T-18 (Atomik Transaction) geçti: 3. adımda hata oluşunca 1. ve 2. adım da tamamen geri alındı.';
    END;
END $$;

ROLLBACK;

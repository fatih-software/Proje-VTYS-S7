-- YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu
-- V5__fonksiyon_tetikleyici.sql: Saklı Fonksiyonlar, Prosedürler ve Tetikleyiciler (Ç8)
-- Hazırlayan: Üye 2 (Fatih Ulupınar)
-- Özel Hata Kodları (ERRCODE):
--   IK003: Eksik sezon fiyatı
--   IK004: Oda kapasitesi aşımı
--   IK010: Grup rezervasyon döngüsü
--   IK011: Bakımda/Kapalı odaya rezervasyon
--   IK012: EER ayrık misafir alt tip ihlali
--   IK013: Fatura tutarını aşan ödeme
--   IK014: Farklı tesise ait ek hizmet
--   IK016: İptal edilmiş rezervasyona yeni kalem ekleme

-- =====================================================================
-- 1. SAKLI FONKSİYONLAR
-- =====================================================================

-- İK-03 & İK-05: Gece bazlı sezon fiyatı ve çocuk tarifesiyle konaklama ücreti hesabı
-- 0-6 yaş çocuk ücretsiz, 7-12 yaş çocuk %50 ücretlidir.
CREATE OR REPLACE FUNCTION fn_konaklama_ucreti_hesapla(
    p_oda_tipi_id   INTEGER,
    p_giris_tarihi  DATE,
    p_cikis_tarihi  DATE,
    p_yetiskin      INTEGER,
    p_cocuk_7_12    INTEGER
)
RETURNS NUMERIC(12,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_gun           DATE;
    v_gecelik_fiyat NUMERIC(12,2);
    v_kisi_carpani  NUMERIC(6,2);
    v_toplam        NUMERIC(12,2) := 0.00;
BEGIN
    IF p_cikis_tarihi <= p_giris_tarihi THEN
        RAISE EXCEPTION 'Çıkış tarihi (%) giriş tarihinden (%) büyük olmalıdır.',
            p_cikis_tarihi, p_giris_tarihi
            USING ERRCODE = '22023';
    END IF;

    v_kisi_carpani := p_yetiskin + (p_cocuk_7_12 * 0.50);
    v_gun := p_giris_tarihi;

    WHILE v_gun < p_cikis_tarihi LOOP
        SELECT sf.gecelik_fiyat
          INTO v_gecelik_fiyat
          FROM sezon_fiyati sf
         WHERE sf.oda_tipi_id = p_oda_tipi_id
           AND v_gun BETWEEN sf.baslangic_tarihi AND sf.bitis_tarihi;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'İK-03 ihlali: oda_tipi_id=% için % tarihli sezon fiyatı tanımlı değil.',
                p_oda_tipi_id, v_gun
                USING ERRCODE = 'IK003';
        END IF;

        v_toplam := v_toplam + ROUND(v_gecelik_fiyat * v_kisi_carpani, 2);
        v_gun := v_gun + 1;
    END LOOP;

    RETURN v_toplam;
END;
$$;

-- İK-06 Yardımcısı: Bir rezervasyonun ilk gece toplam konaklama ücretini hesaplar
CREATE OR REPLACE FUNCTION fn_ilk_gece_ucreti_hesapla(p_rezervasyon_id INTEGER)
RETURNS NUMERIC(12,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_ilk_gece_toplam NUMERIC(12,2) := 0.00;
    v_rec             RECORD;
    v_oda_tipi_id     INTEGER;
    v_gece_tutar      NUMERIC(12,2);
BEGIN
    FOR v_rec IN
        SELECT ro.tesis_id, ro.oda_no, ro.giris_tarihi, ro.yetiskin_sayisi, ro.cocuk_7_12_sayisi
          FROM rezervasyon_odasi ro
         WHERE ro.rezervasyon_id = p_rezervasyon_id
           AND ro.durum = 'AKTIF'
    LOOP
        SELECT o.oda_tipi_id
          INTO v_oda_tipi_id
          FROM oda o
         WHERE o.tesis_id = v_rec.tesis_id
           AND o.oda_no = v_rec.oda_no;

        v_gece_tutar := fn_konaklama_ucreti_hesapla(
            v_oda_tipi_id,
            v_rec.giris_tarihi,
            v_rec.giris_tarihi + 1,
            v_rec.yetiskin_sayisi,
            v_rec.cocuk_7_12_sayisi
        );
        v_ilk_gece_toplam := v_ilk_gece_toplam + v_gece_tutar;
    END LOOP;

    RETURN v_ilk_gece_toplam;
END;
$$;

-- =====================================================================
-- 2. SAKLI PROSEDÜRLER
-- =====================================================================

-- İK-06: Rezervasyon iptal prosedürü (72 saat kuralı)
-- Girişe >72 saat varsa ceza = 0; <=72 saat varsa ceza = ilk gece ücreti.
CREATE OR REPLACE PROCEDURE sp_rezervasyon_iptal_et(
    p_rezervasyon_id INTEGER,
    p_iptal_zamani   TIMESTAMPTZ DEFAULT now()
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_durum          TEXT;
    v_en_erken_giris TIMESTAMPTZ;
    v_ceza           NUMERIC(12,2) := 0.00;
BEGIN
    SELECT durum INTO v_durum
      FROM rezervasyon
     WHERE rezervasyon_id = p_rezervasyon_id
       FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Rezervasyon bulunamadı: %', p_rezervasyon_id
            USING ERRCODE = 'P0002';
    END IF;

    IF v_durum = 'IPTAL' THEN
        RETURN;
    END IF;

    -- En erken giriş zamanı (tesis giriş saatiyle birlikte)
    SELECT MIN((ro.giris_tarihi::timestamp + t.giris_saati) AT TIME ZONE 'Europe/Istanbul')
      INTO v_en_erken_giris
      FROM rezervasyon_odasi ro
      JOIN tesis t ON t.tesis_id = ro.tesis_id
     WHERE ro.rezervasyon_id = p_rezervasyon_id
       AND ro.durum = 'AKTIF';

    IF v_en_erken_giris IS NOT NULL
       AND (v_en_erken_giris - p_iptal_zamani) <= INTERVAL '72 hours' THEN
        v_ceza := fn_ilk_gece_ucreti_hesapla(p_rezervasyon_id);
    END IF;

    UPDATE rezervasyon_odasi
       SET durum = 'IPTAL'
     WHERE rezervasyon_id = p_rezervasyon_id
       AND durum = 'AKTIF';

    UPDATE rezervasyon
       SET durum = 'IPTAL',
           iptal_zamani = p_iptal_zamani,
           iptal_ceza_tutari = v_ceza
     WHERE rezervasyon_id = p_rezervasyon_id;
END;
$$;

-- Ç9: Çok adımlı atomik rezervasyon + oda + isteğe bağlı hizmet + fatura oluşturma prosedürü
CREATE OR REPLACE PROCEDURE sp_yeni_rezervasyon_olustur(
    IN  p_rezervasyon_kodu TEXT,
    IN  p_misafir_id       INTEGER,
    IN  p_personel_id      INTEGER,
    IN  p_tesis_id         INTEGER,
    IN  p_oda_no           TEXT,
    IN  p_giris_tarihi     DATE,
    IN  p_cikis_tarihi     DATE,
    IN  p_yetiskin         INTEGER,
    IN  p_cocuk_0_6        INTEGER DEFAULT 0,
    IN  p_cocuk_7_12       INTEGER DEFAULT 0,
    IN  p_hizmet_id        INTEGER DEFAULT NULL,
    IN  p_hizmet_adet      INTEGER DEFAULT 1,
    INOUT o_rezervasyon_id INTEGER DEFAULT NULL,
    INOUT o_fatura_id      INTEGER DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_konaklama_tutar NUMERIC(12,2);
    v_hizmet_fiyat    NUMERIC(12,2) := 0.00;
    v_hizmet_tutar    NUMERIC(12,2) := 0.00;
    v_genel_toplam    NUMERIC(12,2);
BEGIN
    -- 1. Adım: Rezervasyon başlığı
    INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, personel_id, durum)
    VALUES (p_rezervasyon_kodu, p_misafir_id, p_personel_id, 'ONAYLI')
    RETURNING rezervasyon_id INTO o_rezervasyon_id;

    -- 2. Adım: Oda ataması (kapasite, oda durumu, çakışma ve sezon fiyatı tetikleyicileri devreye girer)
    INSERT INTO rezervasyon_odasi (
        rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi,
        yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum
    )
    VALUES (
        o_rezervasyon_id, p_tesis_id, p_oda_no, p_giris_tarihi, p_cikis_tarihi,
        p_yetiskin, p_cocuk_0_6, p_cocuk_7_12, 0.00, 'AKTIF'
    )
    RETURNING konaklama_tutari INTO v_konaklama_tutar;

    -- 3. Adım: İsteğe bağlı ek hizmet
    IF p_hizmet_id IS NOT NULL THEN
        SELECT birim_fiyat INTO v_hizmet_fiyat
          FROM ek_hizmet
         WHERE hizmet_id = p_hizmet_id;

        INSERT INTO rezervasyon_hizmet (rezervasyon_id, hizmet_id, adet, birim_fiyat, toplam_tutar)
        VALUES (o_rezervasyon_id, p_hizmet_id, p_hizmet_adet, v_hizmet_fiyat, 0.00)
        RETURNING toplam_tutar INTO v_hizmet_tutar;
    END IF;

    -- 4. Adım: Fatura kesimi (%10 KDV)
    v_genel_toplam := ROUND((v_konaklama_tutar + v_hizmet_tutar) * 1.10, 2);
    INSERT INTO fatura (
        fatura_no, rezervasyon_id, konaklama_toplam, hizmet_toplam,
        ceza_toplam, kdv_orani, genel_toplam, durum
    )
    VALUES (
        'FTR-' || p_rezervasyon_kodu, o_rezervasyon_id, v_konaklama_tutar, v_hizmet_tutar,
        0.00, 10.00, v_genel_toplam, 'ACIK'
    )
    RETURNING fatura_id INTO o_fatura_id;
END;
$$;

-- Somutlaştırılmış görünüm yenileme prosedürü
CREATE OR REPLACE PROCEDURE sp_mv_doluluk_yenile()
LANGUAGE plpgsql
AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_tesis_aylik_doluluk;
END;
$$;

-- =====================================================================
-- 3. TETİKLEYİCİ FONKSİYONLARI VE TETİKLEYİCİLER
-- =====================================================================

-- İK-04, İK-11, İK-16, İK-03, İK-05: rezervasyon_odasi BEFORE INSERT/UPDATE denetimleri ve fiyat hesabı
CREATE OR REPLACE FUNCTION fn_trg_rezervasyon_odasi_denetim()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_rez_durum   TEXT;
    v_oda_durum   TEXT;
    v_oda_tipi_id INTEGER;
    v_kapasite    INTEGER;
    v_toplam_kisi INTEGER;
BEGIN
    -- İK-16: İptal edilmiş rezervasyona yeni oda eklenemez
    IF TG_OP = 'INSERT' THEN
        SELECT durum INTO v_rez_durum
          FROM rezervasyon
         WHERE rezervasyon_id = NEW.rezervasyon_id;

        IF v_rez_durum = 'IPTAL' THEN
            RAISE EXCEPTION 'İK-16 ihlali: İptal edilmiş rezervasyona (%) yeni oda eklenemez.',
                NEW.rezervasyon_id
                USING ERRCODE = 'IK016';
        END IF;
    END IF;

    -- Aktif oda ataması için oda durumu, kapasite ve gece bazlı fiyat denetimi
    IF NEW.durum = 'AKTIF' THEN
        SELECT o.durum, o.oda_tipi_id, ot.kapasite
          INTO v_oda_durum, v_oda_tipi_id, v_kapasite
          FROM oda o
          JOIN oda_tipi ot ON ot.oda_tipi_id = o.oda_tipi_id
         WHERE o.tesis_id = NEW.tesis_id
           AND o.oda_no = NEW.oda_no;

        -- İK-11: Bakımda veya kapalı odaya rezervasyon atanamaz
        IF v_oda_durum <> 'MUSAIT' THEN
            RAISE EXCEPTION 'İK-11 ihlali: Tesis % Oda % şu an % durumunda; rezervasyon atanamaz.',
                NEW.tesis_id, NEW.oda_no, v_oda_durum
                USING ERRCODE = 'IK011';
        END IF;

        -- İK-04: Kişi sayısı kapasiteyi aşamaz
        v_toplam_kisi := NEW.yetiskin_sayisi + NEW.cocuk_0_6_sayisi + NEW.cocuk_7_12_sayisi;
        IF v_toplam_kisi > v_kapasite THEN
            RAISE EXCEPTION 'İK-04 ihlali: Kişi sayısı (%) oda kapasitesini (%) aşıyor.',
                v_toplam_kisi, v_kapasite
                USING ERRCODE = 'IK004';
        END IF;

        -- İK-03 & İK-05: Gece bazlı sezon fiyatı ve çocuk tarifesi hesabı
        NEW.konaklama_tutari := fn_konaklama_ucreti_hesapla(
            v_oda_tipi_id,
            NEW.giris_tarihi,
            NEW.cikis_tarihi,
            NEW.yetiskin_sayisi,
            NEW.cocuk_7_12_sayisi
        );
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_rezervasyon_odasi_denetim
    BEFORE INSERT OR UPDATE ON rezervasyon_odasi
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_rezervasyon_odasi_denetim();

-- İK-07: Ana rezervasyon iptal edilince tüm alt (grup) rezervasyonları ve odaları da iptal olur
CREATE OR REPLACE FUNCTION fn_trg_grup_rezervasyon_iptal()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.durum = 'IPTAL' AND OLD.durum <> 'IPTAL' THEN
        -- Önce bu rezervasyonun kendi aktif odalarını iptal et
        UPDATE rezervasyon_odasi
           SET durum = 'IPTAL'
         WHERE rezervasyon_id = NEW.rezervasyon_id
           AND durum = 'AKTIF';

        -- Ardından doğrudan alt rezervasyonları iptal et (tetikleyici özyinelemeli olarak tüm ağaca yayılır)
        UPDATE rezervasyon
           SET durum = 'IPTAL',
               iptal_zamani = COALESCE(iptal_zamani, NEW.iptal_zamani, now())
         WHERE ana_rezervasyon_id = NEW.rezervasyon_id
           AND durum <> 'IPTAL';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_grup_rezervasyon_iptal
    AFTER UPDATE OF durum ON rezervasyon
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_grup_rezervasyon_iptal();

-- İK-10: Grup rezervasyon hiyerarşisinde döngü engelleme
CREATE OR REPLACE FUNCTION fn_trg_rezervasyon_dongu()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_dongu_var BOOLEAN := FALSE;
BEGIN
    IF NEW.ana_rezervasyon_id IS NULL THEN
        RETURN NEW;
    END IF;

    WITH RECURSIVE ust_zincir AS (
        SELECT rezervasyon_id, ana_rezervasyon_id
          FROM rezervasyon
         WHERE rezervasyon_id = NEW.ana_rezervasyon_id
        UNION ALL
        SELECT r.rezervasyon_id, r.ana_rezervasyon_id
          FROM rezervasyon r
          JOIN ust_zincir u ON r.rezervasyon_id = u.ana_rezervasyon_id
    )
    SELECT EXISTS (
        SELECT 1 FROM ust_zincir WHERE rezervasyon_id = NEW.rezervasyon_id
    ) INTO v_dongu_var;

    IF v_dongu_var THEN
        RAISE EXCEPTION 'İK-10 ihlali: Rezervasyon % için grup hiyerarşisinde döngü tespit edildi.',
            NEW.rezervasyon_id
            USING ERRCODE = 'IK010';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_rezervasyon_dongu
    BEFORE INSERT OR UPDATE OF ana_rezervasyon_id ON rezervasyon
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_rezervasyon_dongu();

-- İK-12: EER ayrık uzmanlaşma kontrolü (bireysel_misafir & acente)
CREATE OR REPLACE FUNCTION fn_trg_misafir_alt_tip_kontrol()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tur TEXT;
BEGIN
    SELECT misafir_turu INTO v_tur
      FROM misafir
     WHERE misafir_id = NEW.misafir_id;

    IF TG_TABLE_NAME = 'bireysel_misafir' AND v_tur <> 'BIREYSEL' THEN
        RAISE EXCEPTION 'İK-12 ihlali: misafir_id=% türü %, bireysel_misafir tablosuna eklenemez.',
            NEW.misafir_id, v_tur
            USING ERRCODE = 'IK012';
    ELSIF TG_TABLE_NAME = 'acente' AND v_tur <> 'ACENTE' THEN
        RAISE EXCEPTION 'İK-12 ihlali: misafir_id=% türü %, acente tablosuna eklenemez.',
            NEW.misafir_id, v_tur
            USING ERRCODE = 'IK012';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_bireysel_misafir_tur
    BEFORE INSERT OR UPDATE ON bireysel_misafir
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_misafir_alt_tip_kontrol();

CREATE TRIGGER tg_acente_tur
    BEFORE INSERT OR UPDATE ON acente
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_misafir_alt_tip_kontrol();

-- İK-13: Toplam ödeme fatura genel toplamını aşamaz + fatura durumu otomatik güncellenir
CREATE OR REPLACE FUNCTION fn_trg_odeme_toplam_kontrol()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_fatura_toplam  NUMERIC(12,2);
    v_mevcut_odenen  NUMERIC(12,2);
    v_yeni_toplam    NUMERIC(12,2);
BEGIN
    SELECT genel_toplam INTO v_fatura_toplam
      FROM fatura
     WHERE fatura_id = NEW.fatura_id
       FOR UPDATE;

    SELECT COALESCE(SUM(tutar), 0.00) INTO v_mevcut_odenen
      FROM odeme
     WHERE fatura_id = NEW.fatura_id
       AND (TG_OP = 'INSERT' OR odeme_id <> NEW.odeme_id);

    v_yeni_toplam := v_mevcut_odenen + NEW.tutar;

    IF v_yeni_toplam > v_fatura_toplam THEN
        RAISE EXCEPTION 'İK-13 ihlali: Toplam ödeme (%) fatura tutarını (%) aşıyor.',
            v_yeni_toplam, v_fatura_toplam
            USING ERRCODE = 'IK013';
    END IF;

    UPDATE fatura
       SET durum = CASE
                     WHEN v_yeni_toplam = v_fatura_toplam THEN 'ODENDI'
                     WHEN v_yeni_toplam > 0 THEN 'KISMI_ODENDI'
                     ELSE 'ACIK'
                   END
     WHERE fatura_id = NEW.fatura_id;

    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_odeme_toplam_kontrol
    BEFORE INSERT OR UPDATE ON odeme
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_odeme_toplam_kontrol();

-- İK-14 & İK-16: Ek hizmetin tesise uygunluğu, iptal kilidi ve tutar hesabı
CREATE OR REPLACE FUNCTION fn_trg_rezervasyon_hizmet_kontrol()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_rez_durum     TEXT;
    v_hizmet_tesis  INTEGER;
    v_rez_tesis_var BOOLEAN;
BEGIN
    SELECT durum INTO v_rez_durum
      FROM rezervasyon
     WHERE rezervasyon_id = NEW.rezervasyon_id;

    IF v_rez_durum = 'IPTAL' THEN
        RAISE EXCEPTION 'İK-16 ihlali: İptal edilmiş rezervasyona (%) ek hizmet eklenemez.',
            NEW.rezervasyon_id
            USING ERRCODE = 'IK016';
    END IF;

    SELECT tesis_id INTO v_hizmet_tesis
      FROM ek_hizmet
     WHERE hizmet_id = NEW.hizmet_id;

    SELECT EXISTS (
        SELECT 1
          FROM rezervasyon_odasi ro
         WHERE ro.rezervasyon_id = NEW.rezervasyon_id
           AND ro.tesis_id = v_hizmet_tesis
           AND ro.durum = 'AKTIF'
    ) INTO v_rez_tesis_var;

    IF NOT v_rez_tesis_var THEN
        RAISE EXCEPTION 'İK-14 ihlali: Ek hizmet (%) rezervasyonun aktif oda tesisleriyle eşleşmiyor.',
            NEW.hizmet_id
            USING ERRCODE = 'IK014';
    END IF;

    NEW.toplam_tutar := ROUND(NEW.adet * NEW.birim_fiyat, 2);
    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_rezervasyon_hizmet_kontrol
    BEFORE INSERT OR UPDATE ON rezervasyon_hizmet
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_rezervasyon_hizmet_kontrol();

-- İK-15: Genel JSONB denetim izi tetikleyicisi (rezervasyon, fatura, odeme)
CREATE OR REPLACE FUNCTION fn_trg_denetim_kaydi()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_kayit_id TEXT;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_kayit_id := COALESCE(
            to_jsonb(OLD)->>'rezervasyon_id',
            to_jsonb(OLD)->>'fatura_id',
            to_jsonb(OLD)->>'odeme_id'
        );
        INSERT INTO denetim_gunlugu (tablo_adi, islem_turu, kayit_id, eski_veri, yeni_veri, islem_yapan)
        VALUES (TG_TABLE_NAME, TG_OP, v_kayit_id, to_jsonb(OLD), NULL, current_user);
        RETURN OLD;
    ELSIF TG_OP = 'UPDATE' THEN
        v_kayit_id := COALESCE(
            to_jsonb(NEW)->>'rezervasyon_id',
            to_jsonb(NEW)->>'fatura_id',
            to_jsonb(NEW)->>'odeme_id'
        );
        INSERT INTO denetim_gunlugu (tablo_adi, islem_turu, kayit_id, eski_veri, yeni_veri, islem_yapan)
        VALUES (TG_TABLE_NAME, TG_OP, v_kayit_id, to_jsonb(OLD), to_jsonb(NEW), current_user);
        RETURN NEW;
    ELSE
        v_kayit_id := COALESCE(
            to_jsonb(NEW)->>'rezervasyon_id',
            to_jsonb(NEW)->>'fatura_id',
            to_jsonb(NEW)->>'odeme_id'
        );
        INSERT INTO denetim_gunlugu (tablo_adi, islem_turu, kayit_id, eski_veri, yeni_veri, islem_yapan)
        VALUES (TG_TABLE_NAME, TG_OP, v_kayit_id, NULL, to_jsonb(NEW), current_user);
        RETURN NEW;
    END IF;
END;
$$;

CREATE TRIGGER tg_denetim_rezervasyon
    AFTER INSERT OR UPDATE OR DELETE ON rezervasyon
    FOR EACH ROW EXECUTE FUNCTION fn_trg_denetim_kaydi();

CREATE TRIGGER tg_denetim_fatura
    AFTER INSERT OR UPDATE OR DELETE ON fatura
    FOR EACH ROW EXECUTE FUNCTION fn_trg_denetim_kaydi();

CREATE TRIGGER tg_denetim_odeme
    AFTER INSERT OR UPDATE OR DELETE ON odeme
    FOR EACH ROW EXECUTE FUNCTION fn_trg_denetim_kaydi();

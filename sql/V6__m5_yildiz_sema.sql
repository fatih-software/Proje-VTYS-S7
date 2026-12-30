-- YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu
-- V6__m5_yildiz_sema.sql: Modül M5 Yıldız Şema (dw), Artımlı MERGE ETL ve Analitik MV'ler
-- Not: Göç kuralı gereği V1–V5 dosyalarına dokunulmadan yeni V6 göçü olarak eklenmiştir.

CREATE SCHEMA IF NOT EXISTS dw;

-- =====================================================================
-- 1. BOYUT TABLOLARI (4 Boyut: Tarih, Tesis-Oda, Misafir, Sezon)
-- =====================================================================

-- 1a. Tarih Boyutu (d_tarih)
CREATE TABLE dw.d_tarih (
    tarih_id       INTEGER     PRIMARY KEY, -- YYYYMMDD
    tarih          DATE        NOT NULL UNIQUE,
    yil            INTEGER     NOT NULL,
    ceyrek         INTEGER     NOT NULL,
    ay             INTEGER     NOT NULL,
    ay_adi         VARCHAR(15) NOT NULL,
    hafta          INTEGER     NOT NULL,
    gun            INTEGER     NOT NULL,
    hafta_sonu_mu  BOOLEAN     NOT NULL,
    mevsim         VARCHAR(15) NOT NULL
);

-- 1b. Tesis ve Oda Boyutu (d_tesis_oda — analitik için bilinçli denormalize)
CREATE TABLE dw.d_tesis_oda (
    tesis_id       INTEGER      NOT NULL,
    oda_no         VARCHAR(10)  NOT NULL,
    tesis_adi      VARCHAR(120) NOT NULL,
    tesis_turu     VARCHAR(10)  NOT NULL,
    yildiz_sayisi  INTEGER,
    il             VARCHAR(50)  NOT NULL,
    ilce           VARCHAR(50)  NOT NULL,
    oda_tipi_id    INTEGER      NOT NULL,
    oda_tipi_adi   VARCHAR(80)  NOT NULL,
    kapasite       INTEGER      NOT NULL,
    CONSTRAINT pk_dw_d_tesis_oda PRIMARY KEY (tesis_id, oda_no)
);

-- 1c. Misafir Boyutu (d_misafir — EER üst+alt tip analitik için tek boyutta birleştirildi)
CREATE TABLE dw.d_misafir (
    misafir_id     INTEGER      PRIMARY KEY,
    misafir_turu   VARCHAR(10)  NOT NULL,
    misafir_adi    VARCHAR(150) NOT NULL,
    ulke           VARCHAR(60)  NOT NULL,
    kayit_yili     INTEGER      NOT NULL,
    ilk_giris_ayi  DATE
);

-- 1d. Sezon Boyutu (d_sezon)
CREATE TABLE dw.d_sezon (
    sezon_id          INTEGER     PRIMARY KEY,
    tesis_id          INTEGER     NOT NULL,
    sezon_adi         VARCHAR(80) NOT NULL,
    baslangic_tarihi  DATE        NOT NULL,
    bitis_tarihi      DATE        NOT NULL
);

-- =====================================================================
-- 2. OLGU TABLOSU (Tane düzeyi / Grain: 1 satır = 1 rezervasyon_odasi)
-- =====================================================================
CREATE TABLE dw.f_konaklama_geliri (
    rezervasyon_odasi_id  INTEGER       PRIMARY KEY,
    rezervasyon_id        INTEGER       NOT NULL,
    tarih_id              INTEGER       NOT NULL REFERENCES dw.d_tarih (tarih_id),
    tesis_id              INTEGER       NOT NULL,
    oda_no                VARCHAR(10)   NOT NULL,
    misafir_id            INTEGER       NOT NULL REFERENCES dw.d_misafir (misafir_id),
    sezon_id              INTEGER       REFERENCES dw.d_sezon (sezon_id),
    rezervasyon_durumu    VARCHAR(15)   NOT NULL,
    oda_durumu            VARCHAR(10)   NOT NULL,
    gece_sayisi           INTEGER       NOT NULL,
    yetiskin_sayisi       INTEGER       NOT NULL,
    cocuk_0_6_sayisi      INTEGER       NOT NULL,
    cocuk_7_12_sayisi     INTEGER       NOT NULL,
    toplam_kisi           INTEGER       NOT NULL,
    konaklama_tutari      NUMERIC(12,2) NOT NULL,
    hizmet_payi           NUMERIC(12,2) NOT NULL DEFAULT 0.00,
    ceza_tutari           NUMERIC(12,2) NOT NULL DEFAULT 0.00,
    toplam_gelir          NUMERIC(12,2) NOT NULL,
    yukleme_zamani        TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT fk_dw_f_tesis_oda FOREIGN KEY (tesis_id, oda_no)
        REFERENCES dw.d_tesis_oda (tesis_id, oda_no)
);

CREATE INDEX ix_dw_f_tarih   ON dw.f_konaklama_geliri (tarih_id);
CREATE INDEX ix_dw_f_misafir ON dw.f_konaklama_geliri (misafir_id);
CREATE INDEX ix_dw_f_tesis   ON dw.f_konaklama_geliri (tesis_id, oda_no);
CREATE INDEX ix_dw_f_sezon   ON dw.f_konaklama_geliri (sezon_id);

-- =====================================================================
-- 3. ARTIMLI (INCREMENTAL) MERGE ETL PROSEDÜRÜ
-- =====================================================================
CREATE OR REPLACE PROCEDURE dw.sp_m5_artimli_yukle()
LANGUAGE plpgsql
AS $$
BEGIN
    -- 3.1 Tarih boyutu (2025-01-01 .. 2027-12-31) — MERGE ile idempotent yükleme
    WITH gunler AS (
        SELECT d::date AS tarih
        FROM generate_series(DATE '2025-01-01', DATE '2027-12-31', INTERVAL '1 day') AS d
    ),
    hazir AS (
        SELECT
            to_char(tarih, 'YYYYMMDD')::integer AS tarih_id,
            tarih,
            EXTRACT(YEAR FROM tarih)::integer AS yil,
            EXTRACT(QUARTER FROM tarih)::integer AS ceyrek,
            EXTRACT(MONTH FROM tarih)::integer AS ay,
            (ARRAY['Ocak','Şubat','Mart','Nisan','Mayıs','Haziran',
                   'Temmuz','Ağustos','Eylül','Ekim','Kasım','Aralık'])[EXTRACT(MONTH FROM tarih)::integer] AS ay_adi,
            EXTRACT(WEEK FROM tarih)::integer AS hafta,
            EXTRACT(DAY FROM tarih)::integer AS gun,
            EXTRACT(ISODOW FROM tarih) IN (6, 7) AS hafta_sonu_mu,
            CASE
                WHEN EXTRACT(MONTH FROM tarih) IN (12, 1, 2) THEN 'Kış'
                WHEN EXTRACT(MONTH FROM tarih) IN (3, 4, 5)  THEN 'İlkbahar'
                WHEN EXTRACT(MONTH FROM tarih) IN (6, 7, 8)  THEN 'Yaz'
                ELSE 'Sonbahar'
            END AS mevsim
        FROM gunler
    )
    MERGE INTO dw.d_tarih AS hedef
    USING hazir AS kaynak
       ON hedef.tarih_id = kaynak.tarih_id
    WHEN NOT MATCHED THEN
        INSERT (tarih_id, tarih, yil, ceyrek, ay, ay_adi, hafta, gun, hafta_sonu_mu, mevsim)
        VALUES (kaynak.tarih_id, kaynak.tarih, kaynak.yil, kaynak.ceyrek, kaynak.ay,
                kaynak.ay_adi, kaynak.hafta, kaynak.gun, kaynak.hafta_sonu_mu, kaynak.mevsim);

    -- 3.2 Tesis-Oda boyutu — MERGE
    MERGE INTO dw.d_tesis_oda AS hedef
    USING (
        SELECT
            o.tesis_id, o.oda_no,
            t.ad AS tesis_adi, t.tesis_turu, t.yildiz_sayisi, t.il, t.ilce,
            ot.oda_tipi_id, ot.ad AS oda_tipi_adi, ot.kapasite
        FROM public.oda o
        JOIN public.tesis t ON t.tesis_id = o.tesis_id
        JOIN public.oda_tipi ot ON ot.tesis_id = o.tesis_id AND ot.oda_tipi_id = o.oda_tipi_id
    ) AS kaynak
       ON hedef.tesis_id = kaynak.tesis_id AND hedef.oda_no = kaynak.oda_no
    WHEN MATCHED AND (
        hedef.tesis_adi IS DISTINCT FROM kaynak.tesis_adi OR
        hedef.oda_tipi_adi IS DISTINCT FROM kaynak.oda_tipi_adi OR
        hedef.kapasite IS DISTINCT FROM kaynak.kapasite
    ) THEN
        UPDATE SET
            tesis_adi = kaynak.tesis_adi,
            tesis_turu = kaynak.tesis_turu,
            yildiz_sayisi = kaynak.yildiz_sayisi,
            il = kaynak.il,
            ilce = kaynak.ilce,
            oda_tipi_id = kaynak.oda_tipi_id,
            oda_tipi_adi = kaynak.oda_tipi_adi,
            kapasite = kaynak.kapasite
    WHEN NOT MATCHED THEN
        INSERT (tesis_id, oda_no, tesis_adi, tesis_turu, yildiz_sayisi, il, ilce, oda_tipi_id, oda_tipi_adi, kapasite)
        VALUES (kaynak.tesis_id, kaynak.oda_no, kaynak.tesis_adi, kaynak.tesis_turu, kaynak.yildiz_sayisi,
                kaynak.il, kaynak.ilce, kaynak.oda_tipi_id, kaynak.oda_tipi_adi, kaynak.kapasite);

    -- 3.3 Misafir boyutu — MERGE (ilk aktif giriş ayı kohort analizi için hesaplanır)
    MERGE INTO dw.d_misafir AS hedef
    USING (
        SELECT
            m.misafir_id,
            m.misafir_turu,
            COALESCE(bm.ad || ' ' || bm.soyad, a.unvan) AS misafir_adi,
            m.ulke,
            EXTRACT(YEAR FROM m.kayit_zamani)::integer AS kayit_yili,
            MIN(date_trunc('month', ro.giris_tarihi)::date) FILTER (WHERE ro.durum = 'AKTIF') AS ilk_giris_ayi
        FROM public.misafir m
        LEFT JOIN public.bireysel_misafir bm ON bm.misafir_id = m.misafir_id
        LEFT JOIN public.acente a ON a.misafir_id = m.misafir_id
        LEFT JOIN public.rezervasyon r ON r.misafir_id = m.misafir_id
        LEFT JOIN public.rezervasyon_odasi ro ON ro.rezervasyon_id = r.rezervasyon_id
        GROUP BY m.misafir_id, m.misafir_turu, bm.ad, bm.soyad, a.unvan, m.ulke, m.kayit_zamani
    ) AS kaynak
       ON hedef.misafir_id = kaynak.misafir_id
    WHEN MATCHED AND (
        hedef.misafir_adi IS DISTINCT FROM kaynak.misafir_adi OR
        hedef.ilk_giris_ayi IS DISTINCT FROM kaynak.ilk_giris_ayi
    ) THEN
        UPDATE SET
            misafir_adi = kaynak.misafir_adi,
            ulke = kaynak.ulke,
            ilk_giris_ayi = kaynak.ilk_giris_ayi
    WHEN NOT MATCHED THEN
        INSERT (misafir_id, misafir_turu, misafir_adi, ulke, kayit_yili, ilk_giris_ayi)
        VALUES (kaynak.misafir_id, kaynak.misafir_turu, kaynak.misafir_adi,
                kaynak.ulke, kaynak.kayit_yili, kaynak.ilk_giris_ayi);

    -- 3.4 Sezon boyutu — MERGE
    MERGE INTO dw.d_sezon AS hedef
    USING (
        SELECT sezon_id, tesis_id, ad AS sezon_adi, baslangic_tarihi, bitis_tarihi
        FROM public.sezon
    ) AS kaynak
       ON hedef.sezon_id = kaynak.sezon_id
    WHEN MATCHED AND (
        hedef.sezon_adi IS DISTINCT FROM kaynak.sezon_adi OR
        hedef.bitis_tarihi IS DISTINCT FROM kaynak.bitis_tarihi
    ) THEN
        UPDATE SET
            sezon_adi = kaynak.sezon_adi,
            baslangic_tarihi = kaynak.baslangic_tarihi,
            bitis_tarihi = kaynak.bitis_tarihi
    WHEN NOT MATCHED THEN
        INSERT (sezon_id, tesis_id, sezon_adi, baslangic_tarihi, bitis_tarihi)
        VALUES (kaynak.sezon_id, kaynak.tesis_id, kaynak.sezon_adi,
                kaynak.baslangic_tarihi, kaynak.bitis_tarihi);

    -- 3.5 Olgu tablosu (f_konaklama_geliri) — MERGE ile artımlı yükleme
    MERGE INTO dw.f_konaklama_geliri AS hedef
    USING (
        WITH rez_oda_sayisi AS (
            SELECT rezervasyon_id, COUNT(*) AS oda_sayisi
            FROM public.rezervasyon_odasi
            GROUP BY rezervasyon_id
        ),
        rez_hizmet AS (
            SELECT rezervasyon_id, SUM(toplam_tutar) AS hizmet_toplam
            FROM public.rezervasyon_hizmet
            GROUP BY rezervasyon_id
        )
        SELECT
            ro.rezervasyon_odasi_id,
            ro.rezervasyon_id,
            to_char(ro.giris_tarihi, 'YYYYMMDD')::integer AS tarih_id,
            ro.tesis_id,
            ro.oda_no,
            r.misafir_id,
            sf.sezon_id,
            r.durum AS rezervasyon_durumu,
            ro.durum AS oda_durumu,
            (ro.cikis_tarihi - ro.giris_tarihi) AS gece_sayisi,
            ro.yetiskin_sayisi,
            ro.cocuk_0_6_sayisi,
            ro.cocuk_7_12_sayisi,
            (ro.yetiskin_sayisi + ro.cocuk_0_6_sayisi + ro.cocuk_7_12_sayisi) AS toplam_kisi,
            CASE WHEN ro.durum = 'IPTAL' THEN 0.00 ELSE ro.konaklama_tutari END AS konaklama_tutari,
            CASE WHEN ro.durum = 'IPTAL' THEN 0.00
                 ELSE ROUND(COALESCE(rh.hizmet_toplam, 0.00) / GREATEST(ros.oda_sayisi, 1), 2)
            END AS hizmet_payi,
            ROUND(COALESCE(r.iptal_ceza_tutari, 0.00) / GREATEST(ros.oda_sayisi, 1), 2) AS ceza_tutari,
            CASE WHEN ro.durum = 'IPTAL'
                 THEN ROUND(COALESCE(r.iptal_ceza_tutari, 0.00) / GREATEST(ros.oda_sayisi, 1), 2)
                 ELSE ro.konaklama_tutari + ROUND(COALESCE(rh.hizmet_toplam, 0.00) / GREATEST(ros.oda_sayisi, 1), 2)
            END AS toplam_gelir
        FROM public.rezervasyon_odasi ro
        JOIN public.rezervasyon r ON r.rezervasyon_id = ro.rezervasyon_id
        JOIN public.oda o ON o.tesis_id = ro.tesis_id AND o.oda_no = ro.oda_no
        JOIN rez_oda_sayisi ros ON ros.rezervasyon_id = ro.rezervasyon_id
        LEFT JOIN rez_hizmet rh ON rh.rezervasyon_id = ro.rezervasyon_id
        LEFT JOIN public.sezon_fiyati sf
               ON sf.oda_tipi_id = o.oda_tipi_id
              AND ro.giris_tarihi BETWEEN sf.baslangic_tarihi AND sf.bitis_tarihi
    ) AS kaynak
       ON hedef.rezervasyon_odasi_id = kaynak.rezervasyon_odasi_id
    WHEN MATCHED AND (
        hedef.rezervasyon_durumu IS DISTINCT FROM kaynak.rezervasyon_durumu OR
        hedef.oda_durumu         IS DISTINCT FROM kaynak.oda_durumu OR
        hedef.toplam_gelir       IS DISTINCT FROM kaynak.toplam_gelir
    ) THEN
        UPDATE SET
            rezervasyon_durumu = kaynak.rezervasyon_durumu,
            oda_durumu         = kaynak.oda_durumu,
            konaklama_tutari   = kaynak.konaklama_tutari,
            hizmet_payi        = kaynak.hizmet_payi,
            ceza_tutari        = kaynak.ceza_tutari,
            toplam_gelir       = kaynak.toplam_gelir,
            yukleme_zamani     = now()
    WHEN NOT MATCHED THEN
        INSERT (
            rezervasyon_odasi_id, rezervasyon_id, tarih_id, tesis_id, oda_no,
            misafir_id, sezon_id, rezervasyon_durumu, oda_durumu, gece_sayisi,
            yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, toplam_kisi,
            konaklama_tutari, hizmet_payi, ceza_tutari, toplam_gelir
        )
        VALUES (
            kaynak.rezervasyon_odasi_id, kaynak.rezervasyon_id, kaynak.tarih_id,
            kaynak.tesis_id, kaynak.oda_no, kaynak.misafir_id, kaynak.sezon_id,
            kaynak.rezervasyon_durumu, kaynak.oda_durumu, kaynak.gece_sayisi,
            kaynak.yetiskin_sayisi, kaynak.cocuk_0_6_sayisi, kaynak.cocuk_7_12_sayisi,
            kaynak.toplam_kisi, kaynak.konaklama_tutari, kaynak.hizmet_payi,
            kaynak.ceza_tutari, kaynak.toplam_gelir
        );
END;
$$;

-- İlk yükleme
CALL dw.sp_m5_artimli_yukle();

-- =====================================================================
-- 4. RAPOR PANELİ İÇİN SOMUTLAŞTIRILMIŞ GÖRÜNÜMLER VE YENİLEME PROSEDÜRÜ
-- =====================================================================
CREATE MATERIALIZED VIEW dw.mv_aylik_il_ozet AS
SELECT
    dt.yil,
    dt.ay,
    dt.mevsim,
    dto.il,
    COUNT(*) FILTER (WHERE f.oda_durumu = 'AKTIF') AS aktif_rezervasyon,
    COUNT(*) FILTER (WHERE f.oda_durumu = 'IPTAL') AS iptal_rezervasyon,
    COALESCE(SUM(f.gece_sayisi) FILTER (WHERE f.oda_durumu = 'AKTIF'), 0) AS toplam_oda_gece,
    COALESCE(SUM(f.toplam_gelir), 0.00) AS toplam_gelir
FROM dw.f_konaklama_geliri f
JOIN dw.d_tarih dt ON dt.tarih_id = f.tarih_id
JOIN dw.d_tesis_oda dto ON dto.tesis_id = f.tesis_id AND dto.oda_no = f.oda_no
GROUP BY dt.yil, dt.ay, dt.mevsim, dto.il
WITH DATA;

CREATE UNIQUE INDEX uq_dw_mv_aylik_il_ozet
    ON dw.mv_aylik_il_ozet (yil, ay, il);

CREATE OR REPLACE PROCEDURE dw.sp_m5_panel_yenile()
LANGUAGE plpgsql
AS $$
BEGIN
    CALL dw.sp_m5_artimli_yukle();
    REFRESH MATERIALIZED VIEW CONCURRENTLY dw.mv_aylik_il_ozet;
    REFRESH MATERIALIZED VIEW CONCURRENTLY public.mv_tesis_aylik_doluluk;
END;
$$;

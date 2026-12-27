-- YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu
-- V2__kisitlar.sql: PK, UNIQUE, FK, CHECK ve EXCLUDE kısıtları (Ç5)
-- Hazırlayan: Üye 1 (Berkant Aydın)
-- Ön ekler: pk_ birincil, uq_ benzersiz, fk_ yabancı, ck_ denetim, ex_ dışlama, ix_ indeks
-- btree_gist uzantısı kur.sql içinde kurulur (EXCLUDE için gerekli).

-- =====================================================================
-- 1. BİRİNCİL ANAHTARLAR
-- =====================================================================
ALTER TABLE tesis              ADD CONSTRAINT pk_tesis              PRIMARY KEY (tesis_id);
ALTER TABLE oda_tipi           ADD CONSTRAINT pk_oda_tipi           PRIMARY KEY (oda_tipi_id);
ALTER TABLE oda                ADD CONSTRAINT pk_oda                PRIMARY KEY (tesis_id, oda_no);          -- bileşik PK
ALTER TABLE sezon              ADD CONSTRAINT pk_sezon              PRIMARY KEY (sezon_id);
ALTER TABLE sezon_fiyati       ADD CONSTRAINT pk_sezon_fiyati       PRIMARY KEY (sezon_fiyati_id);
ALTER TABLE misafir            ADD CONSTRAINT pk_misafir            PRIMARY KEY (misafir_id);
ALTER TABLE bireysel_misafir   ADD CONSTRAINT pk_bireysel_misafir   PRIMARY KEY (misafir_id);
ALTER TABLE acente             ADD CONSTRAINT pk_acente             PRIMARY KEY (misafir_id);
ALTER TABLE misafir_telefon    ADD CONSTRAINT pk_misafir_telefon    PRIMARY KEY (misafir_id, telefon_no);   -- bileşik PK
ALTER TABLE personel           ADD CONSTRAINT pk_personel           PRIMARY KEY (personel_id);
ALTER TABLE rezervasyon        ADD CONSTRAINT pk_rezervasyon        PRIMARY KEY (rezervasyon_id);
ALTER TABLE rezervasyon_odasi  ADD CONSTRAINT pk_rezervasyon_odasi  PRIMARY KEY (rezervasyon_odasi_id);
ALTER TABLE ek_hizmet          ADD CONSTRAINT pk_ek_hizmet          PRIMARY KEY (hizmet_id);
ALTER TABLE rezervasyon_hizmet ADD CONSTRAINT pk_rezervasyon_hizmet PRIMARY KEY (rezervasyon_hizmet_id);
ALTER TABLE fatura             ADD CONSTRAINT pk_fatura             PRIMARY KEY (fatura_id);
ALTER TABLE odeme              ADD CONSTRAINT pk_odeme              PRIMARY KEY (odeme_id);
ALTER TABLE denetim_gunlugu    ADD CONSTRAINT pk_denetim_gunlugu    PRIMARY KEY (gunluk_id);

-- =====================================================================
-- 2. BENZERSİZLİK
-- =====================================================================
ALTER TABLE oda_tipi         ADD CONSTRAINT uq_oda_tipi_ad              UNIQUE (tesis_id, ad);
-- fk_oda_oda_tipi bileşik FK'sinin hedefi
ALTER TABLE oda_tipi         ADD CONSTRAINT uq_oda_tipi_tesis           UNIQUE (tesis_id, oda_tipi_id);
ALTER TABLE sezon            ADD CONSTRAINT uq_sezon_ad                 UNIQUE (tesis_id, ad);
ALTER TABLE sezon_fiyati     ADD CONSTRAINT uq_sezon_fiyati_oda_sezon   UNIQUE (oda_tipi_id, sezon_id);
ALTER TABLE bireysel_misafir ADD CONSTRAINT uq_bireysel_misafir_kimlik  UNIQUE (kimlik_no);
ALTER TABLE acente           ADD CONSTRAINT uq_acente_vergi_no          UNIQUE (vergi_no);
ALTER TABLE acente           ADD CONSTRAINT uq_acente_tursab            UNIQUE (tursab_belge_no);
ALTER TABLE personel         ADD CONSTRAINT uq_personel_eposta          UNIQUE (eposta);
ALTER TABLE ek_hizmet        ADD CONSTRAINT uq_ek_hizmet_ad             UNIQUE (tesis_id, ad);
ALTER TABLE rezervasyon      ADD CONSTRAINT uq_rezervasyon_kodu         UNIQUE (rezervasyon_kodu);
ALTER TABLE fatura           ADD CONSTRAINT uq_fatura_no                UNIQUE (fatura_no);
ALTER TABLE fatura           ADD CONSTRAINT uq_fatura_rezervasyon       UNIQUE (rezervasyon_id);

-- =====================================================================
-- 3. YABANCI ANAHTARLAR (gerekçeler: karar_gunlugu.md KG-07 … KG-10)
-- Anahtarlar değişmediği için ON UPDATE her yerde RESTRICT'tir.
-- =====================================================================

-- 3a. Tesise bağlı tanımlar: tesis silinmez, aktif_mi = false yapılır
ALTER TABLE oda_tipi  ADD CONSTRAINT fk_oda_tipi_tesis  FOREIGN KEY (tesis_id) REFERENCES tesis (tesis_id) ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE oda       ADD CONSTRAINT fk_oda_tesis       FOREIGN KEY (tesis_id) REFERENCES tesis (tesis_id) ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE sezon     ADD CONSTRAINT fk_sezon_tesis     FOREIGN KEY (tesis_id) REFERENCES tesis (tesis_id) ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE personel  ADD CONSTRAINT fk_personel_tesis  FOREIGN KEY (tesis_id) REFERENCES tesis (tesis_id) ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE ek_hizmet ADD CONSTRAINT fk_ek_hizmet_tesis FOREIGN KEY (tesis_id) REFERENCES tesis (tesis_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

-- Bileşik FK: odanın tipi aynı tesise ait olmak zorundadır
ALTER TABLE oda ADD CONSTRAINT fk_oda_oda_tipi
    FOREIGN KEY (tesis_id, oda_tipi_id) REFERENCES oda_tipi (tesis_id, oda_tipi_id)
    ON DELETE RESTRICT ON UPDATE RESTRICT;

-- 3b. Tek başına anlamı olmayan satırlar: sahibiyle birlikte silinir
ALTER TABLE sezon_fiyati     ADD CONSTRAINT fk_sezon_fiyati_oda_tipi    FOREIGN KEY (oda_tipi_id) REFERENCES oda_tipi (oda_tipi_id) ON DELETE CASCADE ON UPDATE RESTRICT;
ALTER TABLE sezon_fiyati     ADD CONSTRAINT fk_sezon_fiyati_sezon       FOREIGN KEY (sezon_id)    REFERENCES sezon (sezon_id)       ON DELETE CASCADE ON UPDATE RESTRICT;
ALTER TABLE bireysel_misafir ADD CONSTRAINT fk_bireysel_misafir_misafir FOREIGN KEY (misafir_id)  REFERENCES misafir (misafir_id)   ON DELETE CASCADE ON UPDATE RESTRICT;
ALTER TABLE acente           ADD CONSTRAINT fk_acente_misafir           FOREIGN KEY (misafir_id)  REFERENCES misafir (misafir_id)   ON DELETE CASCADE ON UPDATE RESTRICT;
ALTER TABLE misafir_telefon  ADD CONSTRAINT fk_misafir_telefon_misafir  FOREIGN KEY (misafir_id)  REFERENCES misafir (misafir_id)   ON DELETE CASCADE ON UPDATE RESTRICT;

-- 3c. Rezervasyon ve mali kayıtlar: silinmez, durumu IPTAL yapılır
ALTER TABLE rezervasyon ADD CONSTRAINT fk_rezervasyon_misafir  FOREIGN KEY (misafir_id)         REFERENCES misafir (misafir_id)         ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE rezervasyon ADD CONSTRAINT fk_rezervasyon_ana      FOREIGN KEY (ana_rezervasyon_id) REFERENCES rezervasyon (rezervasyon_id) ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE rezervasyon ADD CONSTRAINT fk_rezervasyon_personel FOREIGN KEY (personel_id)        REFERENCES personel (personel_id)       ON DELETE SET NULL ON UPDATE RESTRICT;

ALTER TABLE rezervasyon_odasi ADD CONSTRAINT fk_rezervasyon_odasi_rezervasyon
    FOREIGN KEY (rezervasyon_id) REFERENCES rezervasyon (rezervasyon_id) ON DELETE RESTRICT ON UPDATE RESTRICT;
-- Bileşik FK: zayıf varlık odaya iki sütunla bağlanılır
ALTER TABLE rezervasyon_odasi ADD CONSTRAINT fk_rezervasyon_odasi_oda
    FOREIGN KEY (tesis_id, oda_no) REFERENCES oda (tesis_id, oda_no) ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE rezervasyon_hizmet ADD CONSTRAINT fk_rezervasyon_hizmet_rezervasyon FOREIGN KEY (rezervasyon_id) REFERENCES rezervasyon (rezervasyon_id) ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE rezervasyon_hizmet ADD CONSTRAINT fk_rezervasyon_hizmet_hizmet      FOREIGN KEY (hizmet_id)      REFERENCES ek_hizmet (hizmet_id)        ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE fatura ADD CONSTRAINT fk_fatura_rezervasyon FOREIGN KEY (rezervasyon_id) REFERENCES rezervasyon (rezervasyon_id) ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE odeme  ADD CONSTRAINT fk_odeme_fatura       FOREIGN KEY (fatura_id)      REFERENCES fatura (fatura_id)           ON DELETE RESTRICT ON UPDATE RESTRICT;
ALTER TABLE odeme  ADD CONSTRAINT fk_odeme_personel     FOREIGN KEY (personel_id)    REFERENCES personel (personel_id)       ON DELETE RESTRICT ON UPDATE RESTRICT;

-- =====================================================================
-- 4. CHECK KISITLARI
-- =====================================================================
ALTER TABLE tesis ADD CONSTRAINT ck_tesis_turu   CHECK (tesis_turu IN ('OTEL', 'PANSIYON', 'BUTIK'));
ALTER TABLE tesis ADD CONSTRAINT ck_tesis_yildiz CHECK (yildiz_sayisi BETWEEN 1 AND 5);

ALTER TABLE oda_tipi ADD CONSTRAINT ck_oda_tipi_kapasite  CHECK (kapasite > 0);
ALTER TABLE oda_tipi ADD CONSTRAINT ck_oda_tipi_metrekare CHECK (metrekare > 0);
ALTER TABLE oda      ADD CONSTRAINT ck_oda_durum          CHECK (durum IN ('MUSAIT', 'BAKIMDA', 'KAPALI'));

-- İK-09 (çok sütunlu)
ALTER TABLE sezon        ADD CONSTRAINT ck_sezon_tarih        CHECK (bitis_tarihi >= baslangic_tarihi);
ALTER TABLE sezon_fiyati ADD CONSTRAINT ck_sezon_fiyati_tarih CHECK (bitis_tarihi >= baslangic_tarihi);
ALTER TABLE sezon_fiyati ADD CONSTRAINT ck_sezon_fiyati_fiyat CHECK (gecelik_fiyat > 0);

ALTER TABLE misafir         ADD CONSTRAINT ck_misafir_turu         CHECK (misafir_turu IN ('BIREYSEL', 'ACENTE'));
ALTER TABLE acente          ADD CONSTRAINT ck_acente_komisyon      CHECK (komisyon_orani BETWEEN 0 AND 100);
ALTER TABLE misafir_telefon ADD CONSTRAINT ck_misafir_telefon_turu CHECK (telefon_turu IN ('CEP', 'IS', 'EV'));
ALTER TABLE personel        ADD CONSTRAINT ck_personel_gorev       CHECK (gorev IN ('RESEPSIYON', 'YONETICI', 'MUHASEBE'));

ALTER TABLE rezervasyon ADD CONSTRAINT ck_rezervasyon_durum
    CHECK (durum IN ('BEKLEMEDE', 'ONAYLI', 'GIRIS_YAPILDI', 'CIKIS_YAPILDI', 'IPTAL'));
-- İK-10'un ilk yarısı; daha uzun döngüleri tg_rezervasyon_dongu yakalar
ALTER TABLE rezervasyon ADD CONSTRAINT ck_rezervasyon_kendine_bagli CHECK (ana_rezervasyon_id <> rezervasyon_id);
-- İptal edilmemiş rezervasyonda iptal zamanı bulunamaz
ALTER TABLE rezervasyon ADD CONSTRAINT ck_rezervasyon_iptal_zamani  CHECK (durum = 'IPTAL' OR iptal_zamani IS NULL);
ALTER TABLE rezervasyon ADD CONSTRAINT ck_rezervasyon_iptal_ceza
    CHECK (iptal_ceza_tutari >= 0 AND (durum = 'IPTAL' OR iptal_ceza_tutari = 0));

-- İK-08 (çok sütunlu)
ALTER TABLE rezervasyon_odasi ADD CONSTRAINT ck_rezervasyon_odasi_tarih    CHECK (cikis_tarihi > giris_tarihi);
-- İK-04'ün "en az 1 yetişkin" kısmı
ALTER TABLE rezervasyon_odasi ADD CONSTRAINT ck_rezervasyon_odasi_yetiskin CHECK (yetiskin_sayisi >= 1);
ALTER TABLE rezervasyon_odasi ADD CONSTRAINT ck_rezervasyon_odasi_cocuk    CHECK (cocuk_0_6_sayisi >= 0 AND cocuk_7_12_sayisi >= 0);
ALTER TABLE rezervasyon_odasi ADD CONSTRAINT ck_rezervasyon_odasi_tutar    CHECK (konaklama_tutari >= 0);
ALTER TABLE rezervasyon_odasi ADD CONSTRAINT ck_rezervasyon_odasi_durum    CHECK (durum IN ('AKTIF', 'IPTAL'));

ALTER TABLE ek_hizmet          ADD CONSTRAINT ck_ek_hizmet_fiyat           CHECK (birim_fiyat >= 0);
ALTER TABLE rezervasyon_hizmet ADD CONSTRAINT ck_rezervasyon_hizmet_adet   CHECK (adet > 0);
ALTER TABLE rezervasyon_hizmet ADD CONSTRAINT ck_rezervasyon_hizmet_fiyat  CHECK (birim_fiyat >= 0);
ALTER TABLE rezervasyon_hizmet ADD CONSTRAINT ck_rezervasyon_hizmet_toplam CHECK (toplam_tutar = adet * birim_fiyat);

ALTER TABLE fatura ADD CONSTRAINT ck_fatura_durum       CHECK (durum IN ('ACIK', 'KISMI_ODENDI', 'ODENDI', 'IPTAL'));
ALTER TABLE fatura ADD CONSTRAINT ck_fatura_kdv         CHECK (kdv_orani BETWEEN 0 AND 100);
ALTER TABLE fatura ADD CONSTRAINT ck_fatura_ara_toplam  CHECK (konaklama_toplam >= 0 AND hizmet_toplam >= 0 AND ceza_toplam >= 0);
-- Saklanan türetilmiş toplamın tutarlılığı (KG-05)
ALTER TABLE fatura ADD CONSTRAINT ck_fatura_genel_toplam
    CHECK (genel_toplam = round((konaklama_toplam + hizmet_toplam + ceza_toplam) * (1 + kdv_orani / 100), 2));

-- İK-13'ün "ödeme pozitif" kısmı
ALTER TABLE odeme ADD CONSTRAINT ck_odeme_tutar_pozitif CHECK (tutar > 0);
ALTER TABLE odeme ADD CONSTRAINT ck_odeme_yontem        CHECK (yontem IN ('NAKIT', 'KREDI_KARTI', 'HAVALE'));

ALTER TABLE denetim_gunlugu ADD CONSTRAINT ck_denetim_gunlugu_islem CHECK (islem_turu IN ('INSERT', 'UPDATE', 'DELETE'));

-- =====================================================================
-- 5. ÇAKIŞMA KISITLARI (EXCLUDE)
-- =====================================================================
-- İK-01: aynı oda + kesişen tarih yasak. '[)' : giriş dahil, çıkış hariç;
-- bu yüzden çıkış günü yeni girişe açıktır. İptal satırları kapsam dışıdır.
ALTER TABLE rezervasyon_odasi ADD CONSTRAINT ex_rezervasyon_odasi_cakisma
    EXCLUDE USING gist (
        tesis_id WITH =,
        oda_no   WITH =,
        daterange(giris_tarihi, cikis_tarihi, '[)') WITH &&
    ) WHERE (durum <> 'IPTAL');

-- İK-02: aynı oda tipi + kesişen fiyat dönemi yasak. '[]' : bitiş günü de döneme dahil
ALTER TABLE sezon_fiyati ADD CONSTRAINT ex_sezon_fiyati_cakisma
    EXCLUDE USING gist (
        oda_tipi_id WITH =,
        daterange(baslangic_tarihi, bitis_tarihi, '[]') WITH &&
    );

-- =====================================================================
-- 6. FK İNDEKSLERİ
-- PostgreSQL FK sütununa kendiliğinden indeks açmaz; V5 tetikleyicileri bunlarla arar.
-- =====================================================================
CREATE INDEX ix_rezervasyon_ana                ON rezervasyon (ana_rezervasyon_id);
CREATE INDEX ix_rezervasyon_odasi_rezervasyon  ON rezervasyon_odasi (rezervasyon_id);
CREATE INDEX ix_rezervasyon_hizmet_rezervasyon ON rezervasyon_hizmet (rezervasyon_id);
CREATE INDEX ix_odeme_fatura                   ON odeme (fatura_id);

-- YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu
-- V1__sema.sql: Tablo tanımları (Ç3, Ç5) — 17 tablo
-- Hazırlayan: Üye 1 (Berkant Aydın)
--
-- Bu dosyada yalnız sütunlar, veri tipleri, NOT NULL, DEFAULT ve IDENTITY vardır.
-- PK, FK, UNIQUE, CHECK ve EXCLUDE kısıtları V2__kisitlar.sql içindedir.
-- Para: numeric(12,2) (float yuvarlama hatası yapar). Zaman: timestamptz.
-- Konaklama günleri: date (gece hesabında saat gerekmez).

-- 1. TESIS: güçlü varlık. Bileşik nitelik "adres" = il, ilce, mahalle_sokak, posta_kodu
CREATE TABLE tesis (
    tesis_id       integer GENERATED ALWAYS AS IDENTITY,
    ad             varchar(120) NOT NULL,
    tesis_turu     varchar(10)  NOT NULL,
    yildiz_sayisi  integer,
    il             varchar(50)  NOT NULL,
    ilce           varchar(50)  NOT NULL,
    mahalle_sokak  varchar(200) NOT NULL,
    posta_kodu     varchar(5),
    giris_saati    time         NOT NULL DEFAULT '14:00',
    cikis_saati    time         NOT NULL DEFAULT '12:00',
    aktif_mi       boolean      NOT NULL DEFAULT true
);

-- 2. ODA_TIPI: güçlü varlık
CREATE TABLE oda_tipi (
    oda_tipi_id  integer GENERATED ALWAYS AS IDENTITY,
    tesis_id     integer     NOT NULL,
    ad           varchar(80) NOT NULL,
    kapasite     integer     NOT NULL,
    metrekare    integer,
    ozellikler   jsonb       NOT NULL DEFAULT '{}'::jsonb
);

-- 3. ODA: zayıf varlık. Sahibi tesis, kısmi anahtarı oda_no
CREATE TABLE oda (
    tesis_id     integer     NOT NULL,
    oda_no       varchar(10) NOT NULL,
    oda_tipi_id  integer     NOT NULL,
    kat          integer     NOT NULL,
    durum        varchar(10) NOT NULL DEFAULT 'MUSAIT'
);

-- 4. SEZON: güçlü varlık
CREATE TABLE sezon (
    sezon_id          integer GENERATED ALWAYS AS IDENTITY,
    tesis_id          integer     NOT NULL,
    ad                varchar(80) NOT NULL,
    baslangic_tarihi  date        NOT NULL,
    bitis_tarihi      date        NOT NULL
);

-- 5. SEZON_FIYATI: oda_tipi ile sezon arasındaki M:N ilişki, niteliği gecelik_fiyat
CREATE TABLE sezon_fiyati (
    sezon_fiyati_id   integer GENERATED ALWAYS AS IDENTITY,
    oda_tipi_id       integer       NOT NULL,
    sezon_id          integer       NOT NULL,
    baslangic_tarihi  date          NOT NULL,
    bitis_tarihi      date          NOT NULL,
    gecelik_fiyat     numeric(12,2) NOT NULL
);

-- 6. MISAFIR: EER üst tip (ayrık uzmanlaşma)
CREATE TABLE misafir (
    misafir_id    integer GENERATED ALWAYS AS IDENTITY,
    misafir_turu  varchar(10)  NOT NULL,
    eposta        varchar(150),
    ulke          varchar(60)  NOT NULL DEFAULT 'Türkiye',
    kayit_zamani  timestamptz  NOT NULL DEFAULT now()
);

-- 7. BIREYSEL_MISAFIR: EER alt tip 1. Anahtarını üst tipten alır, IDENTITY değildir
CREATE TABLE bireysel_misafir (
    misafir_id    integer     NOT NULL,
    ad            varchar(60) NOT NULL,
    soyad         varchar(60) NOT NULL,
    kimlik_no     varchar(20) NOT NULL,
    dogum_tarihi  date        NOT NULL
);

-- 8. ACENTE: EER alt tip 2
CREATE TABLE acente (
    misafir_id       integer      NOT NULL,
    unvan            varchar(150) NOT NULL,
    vergi_no         varchar(10)  NOT NULL,
    tursab_belge_no  varchar(20)  NOT NULL,
    komisyon_orani   numeric(5,2) NOT NULL DEFAULT 0
);

-- 9. MISAFIR_TELEFON: çok değerli nitelik
CREATE TABLE misafir_telefon (
    misafir_id    integer     NOT NULL,
    telefon_no    varchar(20) NOT NULL,
    telefon_turu  varchar(5)  NOT NULL DEFAULT 'CEP'
);

-- 10. PERSONEL: güçlü varlık
CREATE TABLE personel (
    personel_id       integer GENERATED ALWAYS AS IDENTITY,
    tesis_id          integer      NOT NULL,
    ad                varchar(60)  NOT NULL,
    soyad             varchar(60)  NOT NULL,
    gorev             varchar(15)  NOT NULL,
    eposta            varchar(150) NOT NULL,
    ise_giris_tarihi  date         NOT NULL,
    aktif_mi          boolean      NOT NULL DEFAULT true
);

-- 11. REZERVASYON: güçlü varlık. Öz-ilişki: ana_rezervasyon_id (grup rezervasyonu)
CREATE TABLE rezervasyon (
    rezervasyon_id      integer GENERATED ALWAYS AS IDENTITY,
    rezervasyon_kodu    varchar(30)   NOT NULL,
    misafir_id          integer       NOT NULL,
    personel_id         integer,      -- NULL: personelsiz (ör. internetten) rezervasyon
    ana_rezervasyon_id  integer,      -- NULL: gruba bağlı değil ya da kendisi ana
    durum               varchar(15)   NOT NULL DEFAULT 'BEKLEMEDE',
    olusturma_zamani    timestamptz   NOT NULL DEFAULT now(),
    iptal_zamani        timestamptz,
    iptal_ceza_tutari   numeric(12,2) NOT NULL DEFAULT 0,
    notlar              text
);

-- 12. REZERVASYON_ODASI: rezervasyon ile oda arasındaki nitelikli M:N ilişki
CREATE TABLE rezervasyon_odasi (
    rezervasyon_odasi_id  integer GENERATED ALWAYS AS IDENTITY,
    rezervasyon_id        integer       NOT NULL,
    tesis_id              integer       NOT NULL,
    oda_no                varchar(10)   NOT NULL,
    giris_tarihi          date          NOT NULL,
    cikis_tarihi          date          NOT NULL,
    yetiskin_sayisi       integer       NOT NULL DEFAULT 1,
    cocuk_0_6_sayisi      integer       NOT NULL DEFAULT 0,
    cocuk_7_12_sayisi     integer       NOT NULL DEFAULT 0,
    konaklama_tutari      numeric(12,2) NOT NULL DEFAULT 0,
    durum                 varchar(10)   NOT NULL DEFAULT 'AKTIF'
);

-- 13. EK_HIZMET: güçlü varlık
CREATE TABLE ek_hizmet (
    hizmet_id    integer GENERATED ALWAYS AS IDENTITY,
    tesis_id     integer       NOT NULL,
    ad           varchar(100)  NOT NULL,
    kategori     varchar(30)   NOT NULL,
    birim_fiyat  numeric(12,2) NOT NULL,
    aktif_mi     boolean       NOT NULL DEFAULT true
);

-- 14. REZERVASYON_HIZMET: rezervasyon ile ek_hizmet arasındaki nitelikli M:N ilişki
CREATE TABLE rezervasyon_hizmet (
    rezervasyon_hizmet_id  integer GENERATED ALWAYS AS IDENTITY,
    rezervasyon_id         integer       NOT NULL,
    hizmet_id              integer       NOT NULL,
    hizmet_zamani          timestamptz   NOT NULL DEFAULT now(),
    adet                   integer       NOT NULL DEFAULT 1,
    birim_fiyat            numeric(12,2) NOT NULL,
    toplam_tutar           numeric(12,2) NOT NULL DEFAULT 0
);

-- 15. FATURA: güçlü varlık
CREATE TABLE fatura (
    fatura_id         integer GENERATED ALWAYS AS IDENTITY,
    fatura_no         varchar(40)   NOT NULL,
    rezervasyon_id    integer       NOT NULL,
    duzenleme_zamani  timestamptz   NOT NULL DEFAULT now(),
    konaklama_toplam  numeric(12,2) NOT NULL DEFAULT 0,
    hizmet_toplam     numeric(12,2) NOT NULL DEFAULT 0,
    ceza_toplam       numeric(12,2) NOT NULL DEFAULT 0,
    kdv_orani         numeric(5,2)  NOT NULL DEFAULT 10,
    genel_toplam      numeric(12,2) NOT NULL,
    durum             varchar(15)   NOT NULL DEFAULT 'ACIK'
);

-- 16. ODEME: güçlü varlık
CREATE TABLE odeme (
    odeme_id      integer GENERATED ALWAYS AS IDENTITY,
    fatura_id     integer       NOT NULL,
    personel_id   integer       NOT NULL,
    odeme_zamani  timestamptz   NOT NULL DEFAULT now(),
    tutar         numeric(12,2) NOT NULL,
    yontem        varchar(15)   NOT NULL,
    referans_no   varchar(50)
);

-- 17. DENETIM_GUNLUGU: İK-15 denetim izi.
-- Bilerek FK yoktur: silinen kaydın izi de burada kalmalıdır.
CREATE TABLE denetim_gunlugu (
    gunluk_id     bigint GENERATED ALWAYS AS IDENTITY,
    tablo_adi     varchar(63) NOT NULL,
    islem_turu    varchar(10) NOT NULL,
    kayit_id      varchar(50) NOT NULL,
    eski_veri     jsonb,
    yeni_veri     jsonb,
    islem_yapan   varchar(63) NOT NULL DEFAULT current_user,
    islem_zamani  timestamptz NOT NULL DEFAULT now()
);

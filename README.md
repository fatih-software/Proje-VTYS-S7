# YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu

## Proje Bilgileri

| Alan | Değer |
| :--- | :--- |
| **Ders** | YZG3003 Veritabanı Yönetim Sistemleri (Güz 2026–2027) |
| **Senaryo** | **S7 — Otel ve Pansiyon Rezervasyonu** (★★) |
| **VTYS ve Sürüm** | **PostgreSQL 18.4** (gereken uzantı: `btree_gist`) |
| **Derinleşme Modülleri** | **M2** (İşlemler ve Eşzamanlılık) & **M5** (Analitik ve Raporlama) |
| **Varyasyon Kuralları** | *(Ders sorumlusu atamasından sonra eklenecektir)* |

---

## Temiz Kurulum Komutu

Boş bir PostgreSQL 18.4 veritabanında (`proje_s7`) tek komutla kurulum:

```bash
psql -U postgres -d proje_s7 -v ON_ERROR_STOP=1 -f kur.sql
```

Kural testlerini çalıştırma (veritabanını kirletmez, sonunda `ROLLBACK` yapar):

```bash
psql -U postgres -d proje_s7 -v ON_ERROR_STOP=1 -f tests/kural_testleri.sql
```

> **Göç (Migration) Kuralı:** K2 etiketinden sonra teslim edilen `V` dosyaları değiştirilmez; her yeni düzeltme veya ekleme bir sonraki `V` dosyası (`V6__...sql`) olarak eklenir.

---

## Depo Düzeni

```text
Proje-VTYS-S7/
├── README.md
├── kur.sql
├── sql/
│   ├── V1__sema.sql                   # Tablo tanımları (Üye 1)
│   ├── V2__kisitlar.sql               # PK/FK/UQ/CK/EXCLUDE kısıtları (Üye 1)
│   ├── V3__veri.sql                   # Sentetik veri: 20+ ana, 1000+ hareket (Üye 2)
│   ├── V4__gorunumler.sql             # Görünümler + Somutlaştırılmış görünüm (Üye 2 & Üye 3)
│   ├── V5__fonksiyon_tetikleyici.sql  # PL/pgSQL fonksiyonlar & tetikleyiciler (Üye 2)
│   └── V6__m5_yildiz_sema.sql         # Modül M5 yıldız şema (dw), MERGE ETL ve analitik MV'ler
├── scripts/                           # Sentetik veri üretim betiği (Üye 2)
├── sorgular/                          # Q01_...sql – Q15_...sql (Üye 3)
├── tests/
│   └── kural_testleri.sql             # Kendi kendini doğrulayan olumlu/olumsuz testler (Üye 2)
├── modul/
│   ├── m2_eszamanlilik/               # M2 betikleri, kilitleme & deadlock testleri (Üye 1)
│   └── m5_analitik/                   # M5 yıldız şema, MERGE ETL, 8 analitik rapor (Üye 3)
└── docs/
    ├── ortak_sema_sozlesmesi.md       # Ekibin ortak tablo/sütun/kural sözleşmesi
    ├── er_diyagrami.drawio            # ER/EER kaynak diyagramı (Üye 1)
    ├── er_diyagrami.pdf               # ER/EER PDF çıktısı (Üye 1)
    ├── kural_izlenebilirlik.md        # İK → Mekanizma → Test izlenebilirlik tablosu
    ├── karar_gunlugu.md               # En az 10 tasarım kararı
    ├── yz_beyani.md                   # Yapay zekâ kullanım beyanı
    └── rapor.pdf                      # 12–20 sayfa ana rapor + M2 & M5 raporları
```

---

## Ekip ve Katkı Tablosu

| Üye | Ad Soyad / GitHub | Sorumlu Olduğu Bileşenler |
| :--- | :--- | :--- |
| **Üye 1** | **`berkantaydn`** | Ç1 (İş kuralları & izlenebilirlik), Ç2 (ER/EER), Ç3 (7 adımlı dönüşüm), Ç5 (`V1__sema.sql`, `V2__kisitlar.sql`), **Modül M2** (Eşzamanlılık), Karar Günlüğü (4+ kayıt) |
| **Üye 2** | **Fatih Ulupınar (`fatih-software`)** | Ç4 (Normalizasyon & BCNF + Fatura ayrıştırması), Ç6 (`V3__veri.sql` + veri üretim betiği), Ç8 (`V4__gorunumler.sql`, `V5__fonksiyon_tetikleyici.sql`), Ç9 (Çok adımlı transaction & `tests/kural_testleri.sql`), `docs/yz_beyani.md`, Karar Günlüğü (3+ kayıt) |
| **Üye 3** | **Nilay Sezin Yalçın (`nilaysezinyalcin-collab`)** | Ç7 (`sorgular/Q01`–`Q15` + ilk 10 satır çıktıları + ER yolları), Ç8 (Somutlaştırılmış görünüm ve yenileme), **Modül M5** (Yıldız şema, artımlı `MERGE` ETL, 8 analitik rapor), Karar Günlüğü (3+ kayıt) |

---

## Ekip Çalışma Kuralları (Git)

1. `main` dalına doğrudan bozuk kod gönderilmez; her görev kendi dalında (`feat/uye1-sema`, `feat/uye2-veri-trigger`, `feat/uye3-sorgular` vb.) geliştirilip `main` ile birleştirilir.
2. Her commit öncesinde `kur.sql` ve `tests/kural_testleri.sql` sıfır hatayla çalışmalıdır.
3. Tüm tanımlayıcılar **ASCII Türkçe + `snake_case`**, kısıt adları **`pk_` / `fk_` / `uq_` / `ck_` / `ex_`** önekli olmalıdır.


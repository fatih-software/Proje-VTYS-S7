# Ortak Şema ve İş Kuralı Sözleşmesi (S7 — Otel ve Pansiyon Rezervasyonu)

Bu belge, 3 kişilik ekibin (`Üye 1`, `Üye 2`, `Üye 3`) birbiriyle çakışmadan paralel çalışabilmesi için **kesin tablo, sütun, kısıt ve iş kuralı sözleşmesidir**.
Tüm tanımlayıcılar **ASCII Türkçe + `snake_case`**, parasal alanlar **`numeric(12,2)`**, zaman alanları **`timestamptz`** olarak belirlenmiştir.

---

## 1. Tablo Listesi (17 Tablo — Ç2 & Ç3 Asgari Yapılarının Tamamı)

| # | Tablo Adı | Ç2 / Ç3 Rolü | Birincil Anahtar | Temel Sütunlar |
| :-: | :--- | :--- | :--- | :--- |
| 1 | `tesis` | Güçlü varlık + Bileşik nitelik (adres) | `tesis_id` (IDENTITY) | `ad`, `tesis_turu` (`OTEL`/`PANSIYON`/`BUTIK`), `yildiz_sayisi`, `il`, `ilce`, `mahalle_sokak`, `posta_kodu`, `giris_saati`, `cikis_saati`, `aktif_mi` |
| 2 | `oda_tipi` | Güçlü varlık | `oda_tipi_id` (IDENTITY) | `tesis_id` (FK), `ad`, `kapasite`, `metrekare`, `ozellikler` (`jsonb`) |
| 3 | `oda` | **Zayıf varlık** (sahibi: `tesis`) | **Bileşik PK:** `(tesis_id, oda_no)` | `tesis_id` (FK), `oda_no`, `oda_tipi_id` (FK), `kat`, `durum` (`MUSAİT`/`BAKIMDA`/`KAPALI` -> ASCII: `MUSAIT`/`BAKIMDA`/`KAPALI`) |
| 4 | `sezon` | Güçlü varlık | `sezon_id` (IDENTITY) | `tesis_id` (FK), `ad`, `baslangic_tarihi`, `bitis_tarihi` |
| 5 | `sezon_fiyati` | M:N ilişki (`oda_tipi` ↔ `sezon`) + **EXCLUDE** | `sezon_fiyati_id` (IDENTITY) | `oda_tipi_id` (FK), `sezon_id` (FK), `baslangic_tarihi`, `bitis_tarihi`, `gecelik_fiyat` (`numeric(12,2)`) |
| 6 | `misafir` | **EER Üst Tip** (ayrık, tam uzmanlaşma) | `misafir_id` (IDENTITY) | `misafir_turu` (`BIREYSEL`/`ACENTE`), `eposta`, `ulke`, `kayit_zamani` (`timestamptz`) |
| 7 | `bireysel_misafir` | EER Alt Tip 1 | `misafir_id` (PK+FK) | `ad`, `soyad`, `kimlik_no`, `dogum_tarihi` |
| 8 | `acente` | EER Alt Tip 2 | `misafir_id` (PK+FK) | `unvan`, `vergi_no`, `tursab_belge_no`, `komisyon_orani` (`numeric(5,2)`) |
| 9 | `misafir_telefon` | **Çok değerli nitelik** (Adım 6) | **Bileşik PK:** `(misafir_id, telefon_no)` | `misafir_id` (FK), `telefon_no`, `telefon_turu` (`CEP`/`IS`/`EV`) |
| 10 | `personel` | Güçlü varlık | `personel_id` (IDENTITY) | `tesis_id` (FK), `ad`, `soyad`, `gorev` (`RESEPSIYON`/`YONETICI`/`MUHASEBE`), `eposta`, `ise_giris_tarihi`, `aktif_mi` |
| 11 | `rezervasyon` | Güçlü varlık + **Öz-ilişki** (Grup rez.) | `rezervasyon_id` (IDENTITY) | `rezervasyon_kodu` (UQ), `misafir_id` (FK), `personel_id` (FK, NULL olabilir), `ana_rezervasyon_id` (FK → `rezervasyon`), `durum` (`BEKLEMEDE`/`ONAYLI`/`GIRIS_YAPILDI`/`CIKIS_YAPILDI`/`IPTAL`), `olusturma_zamani` (`timestamptz`), `iptal_zamani` (`timestamptz`), `iptal_ceza_tutari` (`numeric(12,2)`), `notlar` |
| 12 | `rezervasyon_odasi` | **M:N (nitelikli)** + **Bileşik FK** + **EXCLUDE** | `rezervasyon_odasi_id` (IDENTITY) | `rezervasyon_id` (FK), `tesis_id`, `oda_no` (**Bileşik FK** → `oda`), `giris_tarihi`, `cikis_tarihi`, `yetiskin_sayisi`, `cocuk_0_6_sayisi`, `cocuk_7_12_sayisi`, `konaklama_tutari` (`numeric(12,2)`), `durum` (`AKTIF`/`IPTAL`) |
| 13 | `ek_hizmet` | Güçlü varlık | `hizmet_id` (IDENTITY) | `tesis_id` (FK), `ad`, `kategori`, `birim_fiyat` (`numeric(12,2)`), `aktif_mi` |
| 14 | `rezervasyon_hizmet` | **M:N (nitelikli)** (`rezervasyon` ↔ `ek_hizmet`) | `rezervasyon_hizmet_id` (IDENTITY) | `rezervasyon_id` (FK), `hizmet_id` (FK), `hizmet_zamani` (`timestamptz`), `adet`, `birim_fiyat` (`numeric(12,2)`), `toplam_tutar` (`numeric(12,2)`) |
| 15 | `fatura` | Güçlü varlık | `fatura_id` (IDENTITY) | `fatura_no` (UQ), `rezervasyon_id` (FK, UQ), `duzenleme_zamani` (`timestamptz`), `konaklama_toplam`, `hizmet_toplam`, `ceza_toplam`, `kdv_orani`, `genel_toplam` (`numeric(12,2)`), `durum` (`ACIK`/`KISMI_ODENDI`/`ODENDI`/`IPTAL`) |
| 16 | `odeme` | Güçlü varlık | `odeme_id` (IDENTITY) | `fatura_id` (FK), `personel_id` (FK), `odeme_zamani` (`timestamptz`), `tutar` (`numeric(12,2)`), `yontem` (`NAKIT`/`KREDI_KARTI`/`HAVALE`), `referans_no` |
| 17 | `denetim_gunlugu` | Denetim tablosu (Ç8 tetikleyici + JSONB) | `gunluk_id` (IDENTITY) | `tablo_adi`, `islem_turu` (`INSERT`/`UPDATE`/`DELETE`), `kayit_id`, `eski_veri` (`jsonb`), `yeni_veri` (`jsonb`), `islem_yapan`, `islem_zamani` (`timestamptz`) |

---

## 2. Temel İş Kuralları Listesi (İK-01 … İK-16)

> *(Not: Ders sorumlusunun atayacağı 2 varyasyon kuralı İK-17 ve İK-18 olarak eklenecektir.)*

- **İK-01 (S7-1):** Bir oda aynı geceye iki aktif rezervasyonla atanamaz; çıkış günü sonraki girişe açıktır (`ex_rezervasyon_odasi_cakisma` — `EXCLUDE USING gist` + `daterange(..., '[)') WHERE (durum <> 'IPTAL')`).
- **İK-02 (S7-2a):** Aynı oda tipi için sezon fiyat dönemleri tarih olarak çakışamaz (`ex_sezon_fiyati_cakisma` — `EXCLUDE USING gist`).
- **İK-03 (S7-2b):** Konaklama ücreti her gecenin kendi sezon fiyatıyla ayrı ayrı hesaplanır; tüm geceler için tanımlı sezon fiyatı yoksa rezervasyon reddedilir (`tg_rezervasyon_odasi_fiyat` — `ERRCODE = 'IK003'`).
- **İK-04 (S7-3a):** Odadaki toplam kişi sayısı (`yetiskin_sayisi + cocuk_0_6_sayisi + cocuk_7_12_sayisi`) oda tipinin kapasitesini aşamaz ve en az 1 yetişkin bulunmalıdır (`tg_rezervasyon_odasi_kapasite` — `ERRCODE = 'IK004'`, `ck_rezervasyon_odasi_yetiskin`).
- **İK-05 (S7-3b):** 0–6 yaş çocuk ücretsizdir; 7–12 yaş çocuk gecelik birim fiyatın %50'si oranında ücretlendirilir (konaklama tutarı hesaplama fonksiyonu/tetikleyicisi).
- **İK-06 (S7-4):** Girişe 72 saatten fazla varken iptal ücretsizdir (`iptal_ceza_tutari = 0`); 72 saat veya daha az kalmışsa ilk gecenin ücreti ceza olarak kesilir (`tg_rezervasyon_iptal` / `sp_rezervasyon_iptal_et`).
- **İK-07 (S7-5):** Grup rezervasyonunda bir ana rezervasyon iptal edildiğinde ona bağlı tüm alt rezervasyonlar ve oda atamaları da otomatik iptal olur (`tg_grup_rezervasyon_iptal`).
- **İK-08:** Çıkış tarihi giriş tarihinden kesinlikle büyük olmalıdır (`ck_rezervasyon_odasi_tarih`: `cikis_tarihi > giris_tarihi`).
- **İK-09:** Sezon bitiş tarihi başlangıç tarihinden küçük olamaz (`ck_sezon_tarih`: `bitis_tarihi >= baslangic_tarihi`).
- **İK-10:** Bir rezervasyon kendi kendisinin ana rezervasyonu olamaz ve grup hiyerarşisinde döngü oluşamaz (`ck_rezervasyon_kendine_bagli`, `tg_rezervasyon_dongu` — `ERRCODE = 'IK010'`).
- **İK-11:** Bakımdaki (`BAKIMDA`) veya kapalı (`KAPALI`) bir odaya yeni rezervasyon atanamaz (`tg_oda_durum_kontrol` — `ERRCODE = 'IK011'`).
- **İK-12:** EER ayrık uzmanlaşma kuralı: `misafir_turu = 'BIREYSEL'` olan misafir yalnızca `bireysel_misafir` tablosunda, `'ACENTE'` olan yalnızca `acente` tablosunda bulunabilir (`tg_misafir_alt_tip_kontrol` — `ERRCODE = 'IK012'`).
- **İK-13:** Bir faturaya yapılan toplam ödeme tutarı fatura genel toplamını aşamaz; ödeme tutarı pozitif olmalıdır (`ck_odeme_tutar_pozitif`, `tg_odeme_toplam_kontrol` — `ERRCODE = 'IK013'`).
- **İK-14:** Ek hizmet eklendiğinde, hizmetin rezervasyonun yapıldığı tesise ait olması zorunludur ve fiyat o anki tarife olarak saklanır (`tg_rezervasyon_hizmet_kontrol` — `ERRCODE = 'IK014'`).
- **İK-15:** `rezervasyon`, `fatura` ve `odeme` tablolarındaki kritik değişiklikler eski/yeni JSONB değerleriyle `denetim_gunlugu` tablosuna otomatik kaydedilir (`tg_denetim_kaydi`).
- **İK-16:** İptal edilmiş bir rezervasyona yeni oda veya ek hizmet eklenemez (`tg_iptal_rezervasyon_kilidi` — `ERRCODE = 'IK016'`).


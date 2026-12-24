# Ç4 — Normalizasyon ve BCNF Analizi (S7: Otel ve Pansiyon Rezervasyonu)

**Hazırlayan:** Üye 2 (Fatih Ulupınar)  
**Tarih:** 2026-12-24  

Bu belgede, S7 senaryosundaki **6 çekirdek tablonun** fonksiyonel bağımlılıkları (FD), aday anahtarları ve normal form durumları (BCNF / 3NF) kanıtlanmakta; ayrıca **Otel Konaklama Faturası** belgesi 0NF hâlinden başlayarak adım adım **BCNF**'ye ayrıştırılmaktadır.

---

## Bölüm 1: 6 Çekirdek Tablo için FD, Aday Anahtar ve BCNF Analizi

### 1.1 `tesis` Tablosu
**Şema:** `tesis(tesis_id, ad, tesis_turu, yildiz_sayisi, il, ilce, mahalle_sokak, posta_kodu, giris_saati, cikis_saati, aktif_mi)`

* **Fonksiyonel Bağımlılıklar:**
  * `FD1:` `tesis_id → ad, tesis_turu, yildiz_sayisi, il, ilce, mahalle_sokak, posta_kodu, giris_saati, cikis_saati, aktif_mi`
  * `FD2 (olası coğrafi bağımlılık):` `posta_kodu → il, ilce`
* **Aday Anahtar:** `{tesis_id}`
* **Normal Form Değerlendirmesi:**
  * Eğer `posta_kodu → il, ilce` bağımlılığı katı kabul edilirse, `posta_kodu` süper anahtar olmadığı için geçişli bağımlılık oluşur ve tablo 2NF'de kalırdı.
  * **Tasarım Kararı (3NF/BCNF Gerekçesi):** Türkiye'de kırsal/turistik pansiyon bölgelerinde aynı posta kodu birden fazla mahalle veya sınır bölgesinde paylaşılabilmekte ve adresler bu senaryoda yalnızca tesisin bileşik niteliği (Ç2 gereksinimi) olarak tutulmaktadır (`posta_kodu` deterministik bir anahtar olarak varsayılmamıştır). Bu kabul altında tek geçerli önemsiz olmayan FD `FD1` olup sol tarafı `{tesis_id}` süper anahtardır; dolayısıyla tablo **BCNF**'dedir. *(Not: V10 Adres varyasyon kuralı atanırsa `il → ilce → mahalle` referans tablolarına ayrıştırılacaktır.)*

---

### 1.2 `oda` Tablosu (Zayıf Varlık)
**Şema:** `oda(tesis_id, oda_no, oda_tipi_id, kat, durum)`

* **Fonksiyonel Bağımlılıklar:**
  * `FD1:` `(tesis_id, oda_no) → oda_tipi_id, kat, durum`
* **Aday Anahtar:** `{(tesis_id, oda_no)}` (Bileşik PK)
* **Normal Form Değerlendirmesi:**
  * Kısmi bağımlılık yoktur (`tesis_id` tek başına `oda_tipi_id`, `kat` veya `durum`'u belirlemez; `oda_no` tek başına başka tesislerde tekrarlanır).
  * Geçişli bağımlılık yoktur (`oda_tipi_id` başka bir tablodaki `kapasite`/`metrekare` bilgilerini belirler, bu sütunlar `oda` tablosunda tutulmaz).
  * Tüm önemsiz olmayan FD'lerin sol tarafı süper anahtar olduğundan **`oda` tablosu BCNF'dedir**.

---

### 1.3 `sezon_fiyati` Tablosu
**Şema:** `sezon_fiyati(sezon_fiyati_id, oda_tipi_id, sezon_id, baslangic_tarihi, bitis_tarihi, gecelik_fiyat)`

* **Fonksiyonel Bağımlılıklar:**
  * `FD1:` `sezon_fiyati_id → oda_tipi_id, sezon_id, baslangic_tarihi, bitis_tarihi, gecelik_fiyat`
  * `FD2:` `(oda_tipi_id, sezon_id) → sezon_fiyati_id, baslangic_tarihi, bitis_tarihi, gecelik_fiyat` (bir oda tipinin bir sezonda tek fiyat tanımı vardır — `uq_sezon_fiyati_oda_sezon`)
  * `FD3:` `(oda_tipi_id, baslangic_tarihi) → sezon_fiyati_id, sezon_id, bitis_tarihi, gecelik_fiyat` (`ex_sezon_fiyati_cakisma` nedeniyle aynı oda tipinde aynı başlangıç tarihli iki dönem olamaz)
* **Aday Anahtarlar:** `{sezon_fiyati_id}`, `{(oda_tipi_id, sezon_id)}`, `{(oda_tipi_id, baslangic_tarihi)}`
* **Normal Form Değerlendirmesi:**
  * Tüm önemsiz olmayan FD'lerin sol tarafları birer aday/süper anahtardır.
  * Dolayısıyla **`sezon_fiyati` tablosu BCNF'dedir**.

---

### 1.4 `rezervasyon` Tablosu
**Şema:** `rezervasyon(rezervasyon_id, rezervasyon_kodu, misafir_id, personel_id, ana_rezervasyon_id, durum, olusturma_zamani, iptal_zamani, iptal_ceza_tutari, notlar)`

* **Fonksiyonel Bağımlılıklar:**
  * `FD1:` `rezervasyon_id → rezervasyon_kodu, misafir_id, personel_id, ana_rezervasyon_id, durum, olusturma_zamani, iptal_zamani, iptal_ceza_tutari, notlar`
  * `FD2:` `rezervasyon_kodu → rezervasyon_id, misafir_id, personel_id, ana_rezervasyon_id, durum, olusturma_zamani, iptal_zamani, iptal_ceza_tutari, notlar` (`uq_rezervasyon_kodu`)
* **Aday Anahtarlar:** `{rezervasyon_id}`, `{rezervasyon_kodu}`
* **Normal Form Değerlendirmesi:**
  * `durum = 'IPTAL'` dışındaki durumlarda `iptal_zamani` NULL'dur; bu bir iş kuralıdır (CHECK), fonksiyonel bağımlılık değildir.
  * Tüm önemsiz olmayan FD'lerin sol tarafı aday anahtar olduğundan **`rezervasyon` tablosu BCNF'dedir**.

---

### 1.5 `rezervasyon_odasi` Tablosu
**Şema:** `rezervasyon_odasi(rezervasyon_odasi_id, rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum)`

* **Fonksiyonel Bağımlılıklar:**
  * `FD1:` `rezervasyon_odasi_id → rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum`
* **Aday Anahtar:** `{rezervasyon_odasi_id}`
  * *(Not: İptal edilen bir oda atamasının aynı tarihlerine yeni bir rezervasyon açılabileceği için `(tesis_id, oda_no, giris_tarihi)` tüm satırlar üzerinde değil, yalnızca `durum <> 'IPTAL'` alt kümesinde benzersizdir — `ex_rezervasyon_odasi_cakisma`.)*
* **Normal Form & Bilinçli Denormalizasyon Değerlendirmesi:**
  * `konaklama_tutari`, rezervasyonun yapıldığı andaki gece bazlı sezon fiyatlarının ve çocuk tarifesinin (0–6 ücretsiz, 7–12 %50) hesaplanmış anlık görüntüsüdür (snapshot). Sonradan `sezon_fiyati` değişse bile geçmiş konaklama tutarı bozulmamalıdır.
  * Bu nedenle `konaklama_tutari` bir geçişli bağımlılık değil tarihsel işlem tutarıdır; ayrıca tutarlılığı **`tg_rezervasyon_odasi_fiyat`** tetikleyicisiyle otomatik korunur. Tablo **BCNF**'dedir.

---

### 1.6 `fatura` Tablosu
**Şema:** `fatura(fatura_id, fatura_no, rezervasyon_id, duzenleme_zamani, konaklama_toplam, hizmet_toplam, ceza_toplam, kdv_orani, genel_toplam, durum)`

* **Fonksiyonel Bağımlılıklar:**
  * `FD1:` `fatura_id → fatura_no, rezervasyon_id, duzenleme_zamani, konaklama_toplam, hizmet_toplam, ceza_toplam, kdv_orani, genel_toplam, durum`
  * `FD2:` `fatura_no → fatura_id, ...` (`uq_fatura_no`)
  * `FD3:` `rezervasyon_id → fatura_id, ...` (her rezervasyona tek fatura: `uq_fatura_rezervasyon`)
  * `FD4 (Türetilmiş alan):` `(konaklama_toplam, hizmet_toplam, ceza_toplam, kdv_orani) → genel_toplam`
* **Aday Anahtarlar:** `{fatura_id}`, `{fatura_no}`, `{rezervasyon_id}`
* **Normal Form & Bilinçli Denormalizasyon Değerlendirmesi:**
  * `FD4` nedeniyle `genel_toplam` türetilmiş bir sütundur; saf teorik BCNF açısından `genel_toplam` (ve alt toplamlar) saklanmayıp her sorguda hesaplanabilirdi.
  * **Gerekçe (Karar Günlüğü KG-05):** Yasal fatura belgesinde kesildiği andaki ara toplamlar ve KDV dahil `genel_toplam` değişmez mali kayıt olarak saklanmak zorundadır ve ödeme kontrollerinde (`İK-13`) yüksek performans sağlar.
  * **Tutarlılık Garantisi:** `ck_fatura_genel_toplam` kısıtı ve `V5__fonksiyon_tetikleyici.sql` içindeki `fn_fatura_olustur_veya_guncelle` / `tg_fatura_tutar_koruma` tetikleyicisi ile türetilmiş toplamların tutarsız yazılması engellenir.

---

## Bölüm 2: Otel Konaklama Faturası Belgesinin 0NF → BCNF Ayrıştırması

S7 senaryosunda resepsiyon tarafından misafire kesilen **"Konaklama Faturası"** belgesini önce tek bir normalleştirilmemiş tablo olarak ele alalım ve adım adım BCNF'ye ayrıştıralım.

### Adım 0 — Normalleştirilmemiş Hâl (0NF)

Bir fatura belgesinde fatura üst bilgileri, misafir bilgileri, misafirin birden çok telefonu, konaklanan birden çok oda satırı ve alınan birden çok ek hizmet satırı tekrar eden gruplar hâlinde yer alır:

```text
FATURA_BELGESI (
  fatura_no, duzenleme_zamani, kdv_orani, genel_toplam,
  rezervasyon_kodu, rezervasyon_durum,
  tesis_id, tesis_adi, tesis_il, tesis_ilce,
  misafir_id, misafir_turu, misafir_eposta,
  { telefon_no, telefon_turu },                                          -- Tekrarlayan Grup 1
  { oda_no, oda_tipi_id, oda_tipi_adi, oda_kapasite,
    giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6, cocuk_7_12,
    konaklama_tutari },                                                  -- Tekrarlayan Grup 2
  { hizmet_id, hizmet_adi, hizmet_zamani, adet, birim_fiyat }            -- Tekrarlayan Grup 3
)
```

---

### Adım 1 — 1NF (Atomik Değerler ve Tekrarlayan Grupların Ayrılması)

Tekrarlayan üç grup ayrı ilişkilere çıkarılır; tüm nitelikler atomik hâle getirilir:

1. `R_FATURA_ANA(fatura_no, duzenleme_zamani, kdv_orani, genel_toplam, rezervasyon_kodu, rezervasyon_durum, tesis_id, tesis_adi, tesis_il, tesis_ilce, misafir_id, misafir_turu, misafir_eposta)` — **PK:** `fatura_no`
2. `R_TELEFON(misafir_id, telefon_no, telefon_turu)` — **PK:** `(misafir_id, telefon_no)`
3. `R_FATURA_ODA(fatura_no, tesis_id, oda_no, oda_tipi_id, oda_tipi_adi, oda_kapasite, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6, cocuk_7_12, konaklama_tutari)` — **PK:** `(fatura_no, tesis_id, oda_no, giris_tarihi)`
4. `R_FATURA_HIZMET(fatura_no, hizmet_id, hizmet_zamani, hizmet_adi, adet, birim_fiyat)` — **PK:** `(fatura_no, hizmet_id, hizmet_zamani)`

---

### Adım 2 — 2NF (Kısmi Bağımlılıkların Giderilmesi)

Bileşik anahtarlı tablolardaki kısmi bağımlılıklar belirlenir:
* `R_FATURA_ODA` içinde:
  * `(tesis_id, oda_no) → oda_tipi_id, oda_tipi_adi, oda_kapasite` *(anahtarın tamamına değil yalnızca `(tesis_id, oda_no)` parçasına bağımlı — kısmi bağımlılık!)*
* `R_FATURA_HIZMET` içinde:
  * `hizmet_id → hizmet_adi` *(yalnızca `hizmet_id`'ye bağımlı — kısmi bağımlılık!)*

**2NF Ayrıştırması:**
* `R_FATURA_ODA` bölünür:
  * `R_ODA_DETAY(tesis_id, oda_no, oda_tipi_id, oda_tipi_adi, oda_kapasite)` — **PK:** `(tesis_id, oda_no)`
  * `R_REZ_ODA(fatura_no, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6, cocuk_7_12, konaklama_tutari)` — **PK:** `(fatura_no, tesis_id, oda_no, giris_tarihi)`
* `R_FATURA_HIZMET` bölünür:
  * `R_HIZMET(hizmet_id, hizmet_adi)` — **PK:** `hizmet_id`
  * `R_REZ_HIZMET(fatura_no, hizmet_id, hizmet_zamani, adet, birim_fiyat)` — **PK:** `(fatura_no, hizmet_id, hizmet_zamani)`
* `R_TELEFON(misafir_id, telefon_no, telefon_turu)` zaten 2NF (ve BCNF) durumundadır.

---

### Adım 3 — 3NF (Geçişli Bağımlılıkların Giderilmesi)

Anahtar olmayan nitelikler arasındaki geçişli bağımlılıklar belirlenir:
* `R_FATURA_ANA` içinde:
  * `fatura_no → rezervasyon_kodu → rezervasyon_durum, misafir_id`
  * `misafir_id → misafir_turu, misafir_eposta`
  * `tesis_id → tesis_adi, tesis_il, tesis_ilce`
* `R_ODA_DETAY` içinde:
  * `(tesis_id, oda_no) → oda_tipi_id → oda_tipi_adi, oda_kapasite`

**3NF Ayrıştırması:**
1. `fatura(fatura_no, rezervasyon_kodu, duzenleme_zamani, kdv_orani, genel_toplam)`
2. `rezervasyon(rezervasyon_kodu, misafir_id, rezervasyon_durum)`
3. `misafir(misafir_id, misafir_turu, misafir_eposta)`
4. `misafir_telefon(misafir_id, telefon_no, telefon_turu)`
5. `tesis(tesis_id, tesis_adi, tesis_il, tesis_ilce)`
6. `oda_tipi(oda_tipi_id, tesis_id, oda_tipi_adi, oda_kapasite)`
7. `oda(tesis_id, oda_no, oda_tipi_id)`
8. `rezervasyon_odasi(rezervasyon_kodu, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6, cocuk_7_12, konaklama_tutari)`
9. `ek_hizmet(hizmet_id, hizmet_adi)`
10. `rezervasyon_hizmet(rezervasyon_kodu, hizmet_id, hizmet_zamani, adet, birim_fiyat)`

---

### Adım 4 — BCNF Kontrolü, Kayıpsızlık ve Bağımlılık Koruma Kanıtı

1. **BCNF Kontrolü:**
   * Yukarıdaki 10 ilişkinin her birinde (`fatura`'daki bilinçli denormalize `genel_toplam` hariç, ki tetikleyiciyle korunur) tüm önemsiz olmayan fonksiyonel bağımlılıkların sol tarafı (`X → Y`) ilgili tablonun bir aday/süper anahtarıdır.
   * Yapay anahtarların (`rezervasyon_id`, `fatura_id`, `rezervasyon_odasi_id`) eklenmesi aday anahtar kümesini genişletir ancak yeni bir BCNF ihlali oluşturmaz.
   * Dolayısıyla sonuç şema **BCNF**'dedir.

2. **Kayıpsız Birleştirme (Lossless-Join) Kanıtı:**
   * Her ikili ayrıştırma `(R1, R2)` adımında ortak nitelik kümesi `R1 ∩ R2`, ya `R1`'in ya da `R2`'nin birincil/aday anahtarıdır (`R1 ∩ R2 → R1` veya `R1 ∩ R2 → R2`):
     * `oda_detay ∩ rez_oda = {tesis_id, oda_no}` → `oda_detay`'ın anahtarı.
     * `oda ∩ oda_tipi = {oda_tipi_id}` → `oda_tipi`'nin anahtarı.
     * `hizmet ∩ rez_hizmet = {hizmet_id}` → `hizmet`'in anahtarı.
     * `fatura ∩ rezervasyon = {rezervasyon_kodu}` → `rezervasyon`'un anahtarı.
     * `rezervasyon ∩ misafir = {misafir_id}` → `misafir`'in anahtarı.
     * `oda ∩ tesis = {tesis_id}` → `tesis`'in anahtarı.
   * Heath Teoremi gereği tüm ayrıştırma zinciri **kesinlikle kayıpsızdır (lossless-join)**; doğal birleştirme (`NATURAL JOIN`) yapıldığında sahte satır (spurious tuple) üretilmez.

3. **Bağımlılık Koruyucu (Dependency-Preserving) Kanıtı:**
   * Ayrıştırma öncesindeki tüm temel FD'ler (`fatura_no → ...`, `rezervasyon_kodu → ...`, `misafir_id → ...`, `tesis_id → ...`, `(tesis_id, oda_no) → oda_tipi_id`, `oda_tipi_id → oda_tipi_adi, oda_kapasite`, `hizmet_id → hizmet_adi`) ayrıştırılmış tablolardan **en az birinin kendi içinde** (tablo birleştirmeye gerek kalmadan) denetlenebilmektedir.
   * Yani `(∪ F_i)+ = F+` sağlanmaktadır; ayrıştırma **bağımlılık koruyucudur (dependency-preserving)**.

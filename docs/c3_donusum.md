# Ç3: ER/EER Modelinden İlişkisel Şemaya Dönüşüm (7 Adım)

**Hazırlayan:** Üye 1 (berkantaydn)
**Tarih:** 2026-12-27
**Kaynak diyagram:** `er_diyagrami.drawio` / `er_diyagrami.pdf` (Crow's Foot)
**Sonuç:** `sql/V1__sema.sql` ve `sql/V2__kisitlar.sql`, 17 tablo

Diyagramda yabancı anahtar (FK) yoktur. Aşağıdaki her adım, hangi FK'nin neden ortaya çıktığını gösterir. Altı çizili nitelikler birincil anahtardır (PK).

## Adım 1: Güçlü varlıklar

Her güçlü varlık bir tablo olur ve kendi anahtarı PK olur. Bileşik niteliğin yalnız parçaları sütun olur: `adres` yerine `il`, `ilce`, `mahalle_sokak`, `posta_kodu` yazılır.

| Varlık | Oluşan tablo | PK |
| :--- | :--- | :--- |
| TESIS | `tesis` | <u>tesis_id</u> |
| ODA_TIPI | `oda_tipi` | <u>oda_tipi_id</u> |
| SEZON | `sezon` | <u>sezon_id</u> |
| MISAFIR | `misafir` | <u>misafir_id</u> |
| PERSONEL | `personel` | <u>personel_id</u> |
| REZERVASYON | `rezervasyon` | <u>rezervasyon_id</u> |
| EK_HIZMET | `ek_hizmet` | <u>hizmet_id</u> |
| FATURA | `fatura` | <u>fatura_id</u> |
| ODEME | `odeme` | <u>odeme_id</u> |

Doğal anahtarı olan varlıklarda bu anahtar da UNIQUE olarak korunur: `rezervasyon_kodu`, `fatura_no`.

## Adım 2: Zayıf varlık

ODA, TESIS olmadan tanımlanamaz: "101" numaralı oda birçok otelde vardır. Bu yüzden PK, sahibinin anahtarı ile kısmi anahtarın birleşimidir.

- `oda(`<u>tesis_id, oda_no</u>`, kat, durum)`
- FK: `oda.tesis_id → tesis`

## Adım 3: 1:1 ilişkiler

REZERVASYON ile FATURA arasındaki "faturalanır" ilişkisi 1:1'dir. Her faturanın bir rezervasyonu olmak zorundadır, ama her rezervasyonun faturası olmayabilir. FK, katılımı zorunlu olan FATURA tarafına konur; böylece NULL oluşmaz.

- FK: `fatura.rezervasyon_id → rezervasyon`, NOT NULL
- `uq_fatura_rezervasyon` UNIQUE kısıtı ilişkiyi 1:N olmaktan çıkarıp 1:1 yapar.

## Adım 4: 1:N ilişkiler

FK her zaman "çok" tarafına eklenir.

| İlişki (1 → N) | Eklenen FK | "1" tarafı zorunlu mu? |
| :--- | :--- | :--- |
| TESIS oda tipi tanımlar ODA_TIPI | `oda_tipi.tesis_id` | Evet, NOT NULL |
| TESIS sezon tanımlar SEZON | `sezon.tesis_id` | Evet, NOT NULL |
| TESIS çalıştırır PERSONEL | `personel.tesis_id` | Evet, NOT NULL |
| TESIS hizmet sunar EK_HIZMET | `ek_hizmet.tesis_id` | Evet, NOT NULL |
| ODA_TIPI tipini belirler ODA | `oda.(tesis_id, oda_tipi_id)` bileşik FK | Evet, NOT NULL |
| MISAFIR yapar REZERVASYON | `rezervasyon.misafir_id` | Evet, NOT NULL |
| PERSONEL kaydeder REZERVASYON | `rezervasyon.personel_id` | Hayır, NULL olabilir |
| REZERVASYON grup: ana / alt REZERVASYON (öz-ilişki) | `rezervasyon.ana_rezervasyon_id` | Hayır, NULL olabilir |
| FATURA ödenir ODEME | `odeme.fatura_id` | Evet, NOT NULL |
| PERSONEL tahsil eder ODEME | `odeme.personel_id` | Evet, NOT NULL |

ODA'nın FK'si bileşiktir, çünkü odanın tipi aynı tesise ait olmak zorundadır (KG-10). Öz-ilişkide FK aynı tabloyu gösterir: alt rezervasyon, ana rezervasyonunun anahtarını taşır.

## Adım 5: M:N ilişkiler

Her M:N ilişki ayrı bir tablo olur. Tablo, iki tarafın anahtarını FK olarak ve ilişkinin kendi niteliklerini taşır.

| İlişki | Oluşan tablo | FK'ler | İlişki nitelikleri |
| :--- | :--- | :--- | :--- |
| ODA_TIPI ↔ SEZON (fiyatlandırılır) | `sezon_fiyati` | `oda_tipi_id`, `sezon_id` | `baslangic_tarihi`, `bitis_tarihi`, `gecelik_fiyat` |
| REZERVASYON ↔ ODA (oda ayırır) | `rezervasyon_odasi` | `rezervasyon_id`, `(tesis_id, oda_no)` bileşik FK | `giris_tarihi`, `cikis_tarihi`, `yetiskin_sayisi`, `cocuk_0_6_sayisi`, `cocuk_7_12_sayisi`, `konaklama_tutari`, `durum` |
| REZERVASYON ↔ EK_HIZMET (hizmet alır) | `rezervasyon_hizmet` | `rezervasyon_id`, `hizmet_id` | `hizmet_zamani`, `adet`, `birim_fiyat`, `toplam_tutar` |

Klasik yöntemde PK, iki FK'nin birleşimidir. Burada üç tabloya da yapay anahtar verildi:

- `rezervasyon_odasi`: aynı rezervasyon aynı odayı farklı tarihlerde yeniden alabilir.
- `rezervasyon_hizmet`: aynı hizmet (ör. masaj) bir konaklamada birden çok kez alınabilir.
- `sezon_fiyati`: `(oda_tipi_id, sezon_id)` zaten benzersizdir ve `uq_sezon_fiyati_oda_sezon` ile korunur; yapay anahtar yalnız tek sütunla başvurmayı kolaylaştırır.

## Adım 6: Çok değerli nitelik

Bir misafirin birden çok telefonu olabilir. Tek hücreye liste yazmak 1NF'yi bozacağı için nitelik ayrı tablo olur.

- `misafir_telefon(`<u>misafir_id, telefon_no</u>`, telefon_turu)`
- FK: `misafir_telefon.misafir_id → misafir`

## Adım 7: Üçlü ve daha yüksek dereceli ilişkiler

Modelde ikiden çok varlığı aynı anda bağlayan ilişki yoktur, bu adımda tablo oluşmaz.

## EER eşlemesi: MISAFIR uzmanlaşması

MISAFIR, BIREYSEL_MISAFIR ve ACENTE olarak **ayrık (d)** ve **tam** uzmanlaşır: her misafir tam olarak bu ikisinden biridir.

**Seçilen yol (8A):** üst tip için bir tablo, her alt tip için bir tablo.

- `bireysel_misafir(`<u>misafir_id</u>`, ad, soyad, kimlik_no, dogum_tarihi)`
- `acente(`<u>misafir_id</u>`, unvan, vergi_no, tursab_belge_no, komisyon_orani)`
- İki tabloda da `misafir_id` hem PK hem `misafir` tablosuna FK'dir.

| Seçenek | Neden seçildi / seçilmedi |
| :--- | :--- |
| 8A: üst tip + alt tipler | **Seçildi.** `rezervasyon` ve `misafir_telefon` tek bir `misafir_id`'ye bağlanır, alt tiplerin zorunlu alanları NOT NULL kalır |
| 8B: yalnız alt tip tabloları | `rezervasyon`'un FK'si iki ayrı tabloyu göstermek zorunda kalırdı |
| 8C: tek tablo, tür sütunu | Bireyselde acente alanları, acentede bireysel alanları hep NULL olurdu |

**Kuralların sağlanması:** Ayrıklığı `tg_bireysel_misafir_tur` ve `tg_acente_tur` tetikleyicileri zorlar (İK-12). Tamlık veri tabanında zorlanmaz: alt tip satırı eklenmeden de `misafir` satırı açılabilir. Bunu sağlamak için ertelenmiş (DEFERRABLE) bir kısıt tetikleyicisi gerekir.

## Diyagramda olmayan tablo

`denetim_gunlugu`, İK-15 için tutulan teknik kayıt tablosudur. İş alanına ait bir varlık olmadığı için ER diyagramında yer almaz. FK de taşımaz, çünkü silinen kaydın izi kalmalıdır.

## Özet

| Adım | Oluşan tablo sayısı | Toplam |
| :--- | :---: | :---: |
| 1. Güçlü varlıklar | 9 | 9 |
| 2. Zayıf varlık | 1 | 10 |
| 3. 1:1 ilişki | 0 (FK) | 10 |
| 4. 1:N ilişkiler | 0 (FK) | 10 |
| 5. M:N ilişkiler | 3 | 13 |
| 6. Çok değerli nitelik | 1 | 14 |
| 7. n'li ilişkiler | 0 | 14 |
| EER alt tipleri | 2 | 16 |
| Teknik tablo (`denetim_gunlugu`) | 1 | **17** |

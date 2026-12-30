# Karar Günlüğü — S7 Otel ve Pansiyon Rezervasyonu

> Her kayıt kararın alındığı gün yazılır ve sonradan değiştirilmez. (En az 10 kayıt hedefi.)

## KG-01 · 2026-12-24 · Ana VTYS olarak PostgreSQL 18.4 seçimi
- **Seçenekler:** PostgreSQL 18.4, MySQL 8.x, SQLite 3
- **Seçilen:** PostgreSQL 18.4
- **Gerekçe:** S7 senaryosunun çekirdeğindeki oda-gece çakışması ve sezon tarih çakışması kuralları PostgreSQL'de `btree_gist` ve `EXCLUDE USING gist` ile bildirimsel olarak (yarış durumu olmadan) zorlanabilmektedir. Ayrıca `MATERIALIZED VIEW`, `PL/pgSQL`, `WITH RECURSIVE`, `MERGE` ve `pg_locks` yerleşik olarak desteklenmektedir.
- **Bedeli:** Kurulum aşamasında `btree_gist` uzantısının etkinleştirilmesi gerekir (`kur.sql` içine `CREATE EXTENSION IF NOT EXISTS btree_gist;` eklendi).
- **Yazan:** Üye 2 (Fatih Ulupınar)

## KG-02 · 2026-12-24 · Derinleşme modülleri olarak M2 ve M5 seçimi
- **Seçenekler:** M2+M5, M2+M4, M1+M5, M3+M5
- **Seçilen:** M2 (İşlemler ve Eşzamanlılık) + M5 (Analitik ve Raporlama)
- **Gerekçe:** 3 kişilik ekip için 2 modül zorunludur. Otel rezervasyonunda eşzamanlı aynı oda satışı M2 için doğal bir test alanıdır; sezonluk doluluk, gelir ve iptal analizleri ise M5 yıldız şema ve pencere fonksiyonları için doğrudan gerçekçi iş soruları üretir.
- **Bedeli:** M2'de eşzamanlı 20 istemci testi için Python/psycopg betiği, M5'te ise ayrı analitik şema (`dw`) ve artımlı `MERGE` yüklemesi hazırlanacaktır.
- **Yazan:** Üye 2 (Fatih Ulupınar)

## KG-03 · 2026-12-24 · Misafir EER uzmanlaşması için 3 tablolu (üst tip + 2 alt tip) eşleme
- **Seçenekler:** Tek tablo (NULL sütunlu), İki tablo (üst tip yok), Üç tablo (`misafir` + `bireysel_misafir` + `acente`)
- **Seçilen:** Üç tablo (Seçenek 8A)
- **Gerekçe:** Hem bireysel misafirler hem acenteler `rezervasyon` ve `misafir_telefon` tablolarına ortak `misafir_id` yabancı anahtarıyla bağlanır. Alt tiplerin zorunlu nitelikleri (kimlik no / doğum tarihi vs. vergi no / TÜRSAB no / komisyon oranı) tamamen farklı olduğundan tek tabloda çok sayıda NULL oluşmasını engeller.
- **Bedeli:** Ayrık uzmanlaşmayı (`BIREYSEL` / `ACENTE`) garanti altına almak için alt tip tablolarında `BEFORE INSERT/UPDATE` tetikleyicisi yazılmalıdır.
- **Yazan:** Üye 2 (Fatih Ulupınar)

## KG-04 · 2026-12-24 · Oda varlığının zayıf varlık olarak bileşik anahtarla modellenmesi
- **Seçenekler:** Tekil yapay anahtar (`oda_id`), Bileşik doğal/kısmi anahtar `(tesis_id, oda_no)`
- **Seçilen:** Bileşik PK `(tesis_id, oda_no)`
- **Gerekçe:** Oda numarası (ör. `101`, `204`) tek başına küresel benzersiz değildir, yalnızca bağlı olduğu `tesis` içinde anlamlıdır. Bu tasarım Ç2'deki zayıf varlık ve Ç5'teki bileşik PK + bileşik FK gereksinimlerini yapaylık olmadan doğal biçimde karşılar.
- **Bedeli:** `rezervasyon_odasi` tablosunda iki sütunlu FK (`tesis_id`, `oda_no`) taşınır; ancak sorgularda tesis bazlı filtreleme join gerektirmeden hızlanır.
- **Yazan:** Üye 2 (Fatih Ulupınar)

## KG-05 · 2026-12-24 · `rezervasyon_odasi.konaklama_tutari` ve `fatura.genel_toplam` türetilmiş alanlarının saklanması
- **Seçenekler:** Her sorguda anlık hesaplama (tam normalizasyon), İşlem anında saklama + tetikleyici koruması
- **Seçilen:** İşlem anında saklama + `tg_rezervasyon_odasi_denetim` ve `sp_yeni_rezervasyon_olustur` ile tutarlılık koruması
- **Gerekçe:** Sezon fiyatları veya ek hizmet birim fiyatları yıl içinde değiştiğinde geçmiş rezervasyon ve fatura tutarları değişmemelidir (tarihsel fiyat anlık görüntüsü).
- **Bedeli:** Fiyat güncelleme kurallarının mutlaka tetikleyici/prosedür üzerinden geçmesi gerekir; doğrudan SQL manipülasyonları `tg_rezervasyon_odasi_denetim` tarafından yeniden hesaplanarak korunur.
- **Yazan:** Üye 2 (Fatih Ulupınar)

## KG-06 · 2026-12-24 · Özel SQLSTATE (`IK0xx`) ve `TF000` kural testi standardı
- **Seçenekler:** Varsayılan `P0001` (`raise_exception`), Kurala özel 5 karakterli SQLSTATE (`IK003`–`IK016`) + test başarısızlık kodu `TF000`
- **Seçilen:** Kurala özel SQLSTATE (`IK0xx`) + `TF000`
- **Gerekçe:** Varsayılan `P0001` kullanıldığında olumsuz testler başka bir tetikleyici hatasını da yanlışlıkla "geçti" sayabilmektedir. Kurala özel kodlarla her olumsuz test yalnızca hedeflediği kuralı yakalar.
- **Bedeli:** Tüm yeni tetikleyicilerin hata kodları `V5__fonksiyon_tetikleyici.sql` başlığında ve `kural_izlenebilirlik.md` tablosunda belgelenmelidir.
- **Yazan:** Üye 2 (Fatih Ulupınar)

## KG-07 · 2026-12-27 · Rezervasyon, fatura ve ödeme FK'lerinde ON DELETE RESTRICT
- **Seçenekler:** RESTRICT, CASCADE, SET NULL
- **Seçilen:** RESTRICT (`fk_rezervasyon_odasi_rezervasyon`, `fk_fatura_rezervasyon`, `fk_odeme_fatura`, `fk_rezervasyon_ana` vb.; tesise bağlı tanımlarda da aynı)
- **Gerekçe:** Bu sistemde rezervasyon silinmez, `durum = 'IPTAL'` yapılır; tesis de silinmez, `aktif_mi = false` yapılır. CASCADE olsaydı yanlışlıkla silinen bir rezervasyon faturasını ve ödemelerini de götürürdü.
- **Bedeli:** Hatalı açılmış bir kaydı gerçekten silmek için önce ona bağlı satırlar elle silinmelidir.
- **Yazan:** Üye 1 (berkantaydn)

## KG-08 · 2026-12-27 · Alt tip, telefon ve sezon fiyatında ON DELETE CASCADE
- **Seçenekler:** RESTRICT, CASCADE
- **Seçilen:** CASCADE (`fk_bireysel_misafir_misafir`, `fk_acente_misafir`, `fk_misafir_telefon_misafir`, `fk_sezon_fiyati_sezon`, `fk_sezon_fiyati_oda_tipi`)
- **Gerekçe:** Bu satırların sahibi olmadan anlamı yoktur: misafiri olmayan telefon ya da sezonu olmayan fiyat işe yaramaz. Rezervasyonu olan misafir ise `fk_rezervasyon_misafir` RESTRICT olduğu için zaten silinemez.
- **Bedeli:** Yanlışlıkla silinen bir sezon tüm fiyatlarını da götürür. Geçmiş konaklama tutarları `rezervasyon_odasi` içinde saklandığı için etkilenmez.
- **Yazan:** Üye 1 (berkantaydn)

## KG-09 · 2026-12-27 · Personel silinince rezervasyonda SET NULL, ödemede RESTRICT
- **Seçenekler:** İkisinde de RESTRICT, ikisinde de SET NULL, ayrı eylemler
- **Seçilen:** `fk_rezervasyon_personel` için SET NULL, `fk_odeme_personel` için RESTRICT
- **Gerekçe:** Rezervasyon personelsiz de var olabilir (`personel_id` boş bırakılabilir). Ödemede ise parayı kimin aldığı mali bilgidir, kaybolmamalıdır.
- **Bedeli:** Silinen personelin rezervasyonlarını kimin açtığı ana tabloda görünmez; eski değer yalnız `denetim_gunlugu` tablosunda kalır.
- **Yazan:** Üye 1 (berkantaydn)

## KG-10 · 2026-12-27 · Oda tipinin aynı tesisten olması için bileşik FK
- **Seçenekler:** Tek sütunlu FK `(oda_tipi_id)`, tetikleyici, bileşik FK `(tesis_id, oda_tipi_id)`
- **Seçilen:** Bileşik FK `fk_oda_oda_tipi`
- **Gerekçe:** Tek sütunlu FK, A otelinin odasına B otelinin oda tipinin verilmesine izin verirdi; o zaman kapasite ve fiyat yanlış otelden gelirdi. Bildirimsel kısıt tetikleyiciden daha basit ve güvenlidir.
- **Bedeli:** `oda_tipi_id` zaten benzersizken, FK'ye hedef olsun diye `oda_tipi` üzerinde fazladan `uq_oda_tipi_tesis` indeksi tutulur.
- **Yazan:** Üye 1 (berkantaydn)

## KG-11 · 2026-12-27 · ER/EER diyagramında Crow's Foot gösterimi
- **Seçenekler:** Chen, Crow's Foot
- **Seçilen:** Crow's Foot; M:N ilişkilerin nitelikleri ilişkiye bağlı ayrı kutuda, uzmanlaşma EER'deki "d" dairesiyle gösterildi
- **Gerekçe:** Modelde 12 varlık ve 70'ten fazla nitelik var. Chen'de her nitelik ayrı bir oval olur ve diyagram tek sayfada okunmaz. Crow's Foot'ta nitelikler kutunun içinde listelenir, uçtaki simge en az ve en çok sayıyı birlikte gösterir.
- **Bedeli:** Crow's Foot'ta zayıf varlık, bileşik ve çok değerli nitelik için standart bir simge yoktur. Bunlar için çift çerçeve, girintili liste ve { } kullanıldı, anlamları diyagramın açıklama kutusuna yazıldı.
- **Yazan:** Üye 1 (berkantaydn)

## KG-12 · 2026-12-27 · Oda satışında kilitleme ve yalıtım düzeyi
- **Seçenekler:** Yalnız EXCLUDE kısıtı, READ COMMITTED + `SELECT … FOR UPDATE`, SERIALIZABLE + yeniden deneme
- **Seçilen:** EXCLUDE kısıtı son güvence, uygulamada READ COMMITTED + oda satırında `FOR UPDATE`; birden çok oda `ORDER BY tesis_id, oda_no` sırasıyla kilitlenir
- **Gerekçe:** 20 istemcili testte üç yöntem de çift satışı önledi. Karışık yükte `FOR UPDATE` 234 ms, SERIALIZABLE 897 ms ve 355 yeniden deneme sürdü. `FOR UPDATE` ile kullanıcı kısıt hatası yerine doğrudan "oda dolu" cevabı alır. Sıralı kilitleme deadlock'u önler.
- **Bedeli:** Aynı odayı isteyenler birbirini bekler. Her geliştirici kilidi kontrolden önce ve doğru sırayla almayı bilmek zorundadır; unutursa yalnız EXCLUDE kısıtı korur.
- **Yazan:** Üye 1 (berkantaydn)

## KG-13 · 2026-12-30 · M5 yıldız şema olgu tablosu için tane düzeyi (grain) seçimi
- **Seçenekler:** Rezervasyon başlığı (`rezervasyon_id`), Oda rezervasyon satırı (`rezervasyon_odasi_id`), Günlük oda-gece satırı
- **Seçilen:** Oda rezervasyon satırı (`rezervasyon_odasi_id`)
- **Gerekçe:** Bir rezervasyon birden çok oda içerebilir; başlık düzeyinde oda tipi ve kapasite analizi kaybolurdu. Günlük genişletme ise `1.150` satırı 3–4 kat büyütüp ek hizmet/ceza paylaştırmasını karmaşıklaştırırdı. `rezervasyon_odasi_id` düzeyi hem oda tipi/tesis kırılımını hem de `gece_sayisi`, `konaklama_tutari`, `hizmet_payi` ve `ceza_tutari` ölçütlerini eksiksiz taşır.
- **Bedeli:** Birden fazla sezonu kesen çok geceli konaklamalar olgu tablosunda giriş tarihinin sezonuna (`sezon_id`) bağlanır; tam gece-bazlı sezon geçişi analizi gerektiğinde OLTP `Q03` sorgusu kullanılır.
- **Yazan:** Üye 2 (Fatih Ulupınar — Üye 3 M5 teslimatı kapsamında)

## KG-14 · 2026-12-30 · Analitik katman için ayrı `dw` şeması ve `MERGE` artımlı ETL
- **Seçenekler:** `public` şemasında özet tablolar + `TRUNCATE/INSERT`, Ayrı `dw` şeması + `MERGE INTO` artımlı yükleme
- **Seçilen:** Ayrı `dw` şeması (`sql/V6__m5_yildiz_sema.sql`) + `dw.sp_m5_artimli_yukle()` (`MERGE`)
- **Gerekçe:** İşlemsel tablolar ile analitik tabloları ad alanı düzeyinde ayırmak yetki yönetimini ve bakım kolaylığını artırır. `MERGE` ile yalnızca yeni eklenen veya durumu/tutarı değişen satırlar güncellendiği için artımlı yükleme idempotenttir ve tekrar eden satır riskini ortadan kaldırır.
- **Bedeli:** `V1`–`V5` K2 göç kuralı gereği dondurulduğu için yıldız şema yeni bir göç dosyası (`V6__m5_yildiz_sema.sql`) olarak eklenmiş ve `kur.sql` zincirine bağlanmıştır.
- **Yazan:** Üye 2 (Fatih Ulupınar — Üye 3 M5 teslimatı kapsamında)

## KG-15 · 2026-12-30 · Anti-join'de `NOT EXISTS` ve somutlaştırılmış görünümlerde `CONCURRENTLY` yenileme
- **Seçenekler:** Anti-join için `NOT IN` vs `NOT EXISTS`; MV yenileme için standart `REFRESH` vs `REFRESH CONCURRENTLY`
- **Seçilen:** Tüm anti-join ve bölme sorgularında (`Q04`, `Q10`) `NOT EXISTS`; `dw.mv_aylik_il_ozet` ve `mv_tesis_aylik_doluluk` için benzersiz indeks + `REFRESH MATERIALIZED VIEW CONCURRENTLY`
- **Gerekçe:** Alt sorgu `NULL` döndürdüğünde `NOT IN` boş sonuç üretir (üç değerli mantık tuzağı); `NOT EXISTS` NULL-güvenlidir. `CONCURRENTLY` ise yenileme sırasında rapor panelindeki okuma sorgularını `ACCESS EXCLUSIVE` kilidiyle bloklamaz.
- **Bedeli:** `CONCURRENTLY` için her somutlaştırılmış görünüm üzerinde fazladan bir `UNIQUE INDEX` tanımlanması gerekir ve yenileme süresi standart `REFRESH`'e göre hafifçe uzar.
- **Yazan:** Üye 2 (Fatih Ulupınar — Üye 3 Ç7/M5 teslimatı kapsamında)


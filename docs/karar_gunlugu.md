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



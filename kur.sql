-- YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu
-- Temiz kurulum komutu:
--   psql -U postgres -d proje_s7 -v ON_ERROR_STOP=1 -f kur.sql

\set ON_ERROR_STOP on

-- Çakışma kısıtları (EXCLUDE USING gist) için gerekli uzantı
CREATE EXTENSION IF NOT EXISTS btree_gist;

\ir sql/V1__sema.sql
\ir sql/V2__kisitlar.sql
\ir sql/V3__veri.sql
\ir sql/V4__gorunumler.sql
\ir sql/V5__fonksiyon_tetikleyici.sql
\ir sql/V6__m5_yildiz_sema.sql


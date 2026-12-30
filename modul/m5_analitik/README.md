# Modül M5 — Analitik ve Raporlama (S7)

Bu klasör, işlemsel (OLTP) S7 veritabanından türetilen **`dw` yıldız şemasını**, **`MERGE` tabanlı artımlı ETL** doğrulamasını ve **8 analitik raporu** içerir.

## Dosyalar
- `../../sql/V6__m5_yildiz_sema.sql` — `dw` şeması (4 boyut: `d_tarih`, `d_tesis_oda`, `d_misafir`, `d_sezon`; 1 olgu: `f_konaklama_geliri`), `dw.sp_m5_artimli_yukle()` (`MERGE`) ve `dw.mv_aylik_il_ozet` (`MATERIALIZED VIEW`). `kur.sql` içinden otomatik kurulur.
- `01_artimli_merge_testi.sql` — Yeni rezervasyon ekleme ve geç iptal sonrası artımlı `MERGE` davranışının `BEGIN ... ROLLBACK` içinde canlı doğrulaması.
- `02_analitik_raporlar.sql` — Yönergedeki tüm analitik rapor kalemlerini karşılayan 8 rapor (R1–R8).
- `ara_not.md` — K3 teslimi için 1 sayfalık modül ara notu.
- `sonuclar/` — PostgreSQL 18.4 üzerinde çalıştırılmış ham rapor ve ETL çıktıları.
- `../../docs/m5_raporu.md` ve `../../docs/m5_raporu.pdf` — 4–6 sayfalık M5 modül raporu.

## Çalıştırma Komutları
```bash
# Artımlı MERGE ETL doğrulaması (veriyi değiştirmez, ROLLBACK yapar)
psql -U postgres -d proje_s7 -v ON_ERROR_STOP=1 -f modul/m5_analitik/01_artimli_merge_testi.sql

# 8 Analitik Rapor (R1–R8)
psql -U postgres -d proje_s7 -v ON_ERROR_STOP=1 -f modul/m5_analitik/02_analitik_raporlar.sql
```

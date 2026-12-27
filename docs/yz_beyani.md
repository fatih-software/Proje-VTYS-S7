# Yapay Zekâ Kullanım Beyanı

Bu belge, YZG3003 VTYS Dönem Projesi yönergesinin 10. bölümü gereği proje sürecinde yararlanılan yapay zekâ araçlarının şeffaf beyanını içerir.

| Tarih | Araç ve Sürüm | Kullanım Amacı | Örnek İstem (Özet) | Doğrulama Yöntemi |
| :--- | :--- | :--- | :--- | :--- |
| 2026-12-24 | Antigravity (Gemini) | Yönerge analizi, depo iskeleti kurulumu ve 3 kişilik ortak şema sözleşmesinin taslaklandırılması | "Yönergeyi oku, S7 senaryosu için PostgreSQL 18 + M2/M5 mimarisini ve 3 kişilik eşit görev dağılımını çıkar." | Yönerge Bölüm 4, 5, 7 ve 8 gereksinimleriyle tek tek karşılaştırılarak kontrol edildi. |
| 2026-12-24 | Antigravity (Gemini) | Ç4 normalizasyon belgesi, `scripts/veri_uret.py` sentetik veri üretim betiği, `V4`/`V5` görünümler & tetikleyiciler ve `tests/kural_testleri.sql` taslağı | "Üye 2 görevlerini (Ç4, Ç6, Ç8, Ç9) ortak şema sözleşmesine göre oluştur." | `veri_uret.py` çalıştırılarak 1.000+ hareket satırı doğrulandı; PostgreSQL 18.4 üzerinde `kur.sql` + `kural_testleri.sql` ile doğrulanacaktır. |
| 2026-12-27 | Claude (Claude Opus 5.6) | `sql/V1__sema.sql`, `sql/V2__kisitlar.sql` , karar günlüğü KG-07 – KG-10 taslağı ve `V5__fonksiyon_tetikleyici.sql` içindeki `sp_yeni_rezervasyon_olustur` parametre düzeltmesi | "Repodaki ortak şema sözleşmesine göre Üye 1'in V1 ve V2 dosyalarını hazırla." | Boş bir PostgreSQL 18.4 veritabanında V1–V4 hatasız kuruldu; V5'teki parametre düzeltmesiyle `kur.sql` ve `tests/kural_testleri.sql` baştan sona hatasız çalıştı. |
| 2026-12-27 | Claude (Claude Opus 5.6) | `docs/er_diyagrami` (drawio, pdf), `docs/c3_donusum.md`, izlenebilirlik tablosundaki tetikleyici adlarının kontrolü, KG-11 taslağı | "Issue #2'deki ölçütlere göre ER/EER diyagramını ve 7 adımlı dönüşümü hazırla." | Diyagramdaki varlık ve nitelikler V1 ile, tetikleyici adları V5 ile karşılaştırıldı; yönergedeki asgari yapılar tek tek kontrol edildi. |

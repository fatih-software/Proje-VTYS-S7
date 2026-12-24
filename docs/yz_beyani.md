# Yapay Zekâ Kullanım Beyanı

Bu belge, YZG3003 VTYS Dönem Projesi yönergesinin 10. bölümü gereği proje sürecinde yararlanılan yapay zekâ araçlarının şeffaf beyanını içerir.

| Tarih | Araç ve Sürüm | Kullanım Amacı | Örnek İstem (Özet) | Doğrulama Yöntemi |
| :--- | :--- | :--- | :--- | :--- |
| 2026-12-24 | Antigravity (Gemini) | Yönerge analizi, depo iskeleti kurulumu ve 3 kişilik ortak şema sözleşmesinin taslaklandırılması | "Yönergeyi oku, S7 senaryosu için PostgreSQL 18 + M2/M5 mimarisini ve 3 kişilik eşit görev dağılımını çıkar." | Yönerge Bölüm 4, 5, 7 ve 8 gereksinimleriyle tek tek karşılaştırılarak kontrol edildi. |
| 2026-12-24 | Antigravity (Gemini) | Ç4 normalizasyon belgesi, `scripts/veri_uret.py` sentetik veri üretim betiği, `V4`/`V5` görünümler & tetikleyiciler ve `tests/kural_testleri.sql` taslağı | "Üye 2 görevlerini (Ç4, Ç6, Ç8, Ç9) ortak şema sözleşmesine göre oluştur." | `veri_uret.py` çalıştırılarak 1.000+ hareket satırı doğrulandı; PostgreSQL 18.4 üzerinde `kur.sql` + `kural_testleri.sql` ile doğrulanacaktır. |


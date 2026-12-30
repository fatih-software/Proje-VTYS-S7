# Modül M5 — K3 Ara Notu (Analitik ve Raporlama)

**Senaryo:** S7 — Otel ve Pansiyon Rezervasyonu  
**VTYS:** PostgreSQL 18.4  
**Tarih:** 2026-12-30  

## 1. Yıldız Şema Tasarımı (`dw` Şeması)
İşlemsel (`public`) şemadaki 17 normalize tablo, analitik sorgularda çoklu birleştirme maliyetini azaltmak ve zaman/coğrafya bazlı toplulaştırmaları sadeleştirmek amacıyla ayrı bir `dw` şemasında yıldız şema olarak modellenmiştir (`sql/V6__m5_yildiz_sema.sql`):

* **Olgu Tablosu (`dw.f_konaklama_geliri`):** Tane düzeyi (grain) tek bir `rezervasyon_odasi_id` satırıdır. Ölçütler: `gece_sayisi`, `toplam_kisi`, `konaklama_tutari`, `hizmet_payi`, `ceza_tutari`, `toplam_gelir`.
* **4 Boyut Tablosu:**
  1. `dw.d_tarih` (2025–2027 takvim boyutu: yıl, çeyrek, ay, hafta, hafta sonu, mevsim).
  2. `dw.d_tesis_oda` (`tesis + oda_tipi + oda` bilinçli denormalize tek boyut).
  3. `dw.d_misafir` (`misafir + bireysel_misafir + acente` EER birleşimi + kohort için `ilk_giris_ayi`).
  4. `dw.d_sezon` (sezon dönemleri).

## 2. Artımlı Yükleme (`MERGE`) ve Panel Yenileme
* `dw.sp_m5_artimli_yukle()` prosedürü tüm boyutlar ve olgu tablosu için PostgreSQL 18.4 **`MERGE INTO`** komutunu kullanır; yalnız yeni eklenen (`WHEN NOT MATCHED`) veya durumu/tutarı değişen (`WHEN MATCHED AND ... IS DISTINCT FROM ...`) satırları günceller.
* Rapor paneli `dw.mv_aylik_il_ozet` ve `public.mv_tesis_aylik_doluluk` somutlaştırılmış görünümleri üzerine kuruludur; benzersiz indeksler sayesinde `dw.sp_m5_panel_yenile()` okuyucuları kilitlemeden `REFRESH MATERIALIZED VIEW CONCURRENTLY` çalıştırır.

## 3. Planlanan ve Tamamlanan 8 Analitik Rapor
R1 (`ROLLUP`), R2 (`GROUPING SETS`), R3 (3 aylık hareketli ortalama), R4 (`PERCENTILE_CONT` P50/P75/P90 + `NTILE(4)`), R5 (çeyreklik misafir kohort/tutma analizi), R6 (2025 vs 2026 `LAG` YoY kıyaslaması), R7 (her mevsimde ilk 3 tesis), R8 (iptal/ceza analizi + somutlaştırılmış görünüm paneli).

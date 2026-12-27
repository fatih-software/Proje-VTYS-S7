# Kural İzlenebilirlik Tablosu — S7 Otel ve Pansiyon Rezervasyonu

| İK | İş Kuralı | Mekanizma | Nesne Adı | Testler |
| :--- | :--- | :--- | :--- | :--- |
| İK-01 | Aynı oda aynı geceye iki aktif rezervasyona atanamaz; çıkış günü sonraki girişe açıktır | `EXCLUDE USING gist` | `ex_rezervasyon_odasi_cakisma` | T-01a, T-01b |
| İK-02 | Aynı oda tipi için sezon fiyat dönemleri çakışamaz | `EXCLUDE USING gist` | `ex_sezon_fiyati_cakisma` | T-02a, T-02b |
| İK-03 | Konaklama ücreti her gecenin sezon fiyatıyla hesaplanır; eksik gece fiyatı reddedilir | `BEFORE INSERT/UPDATE` tetikleyici | `tg_rezervasyon_odasi_denetim` | T-03a, T-03b |
| İK-04 | Odadaki kişi sayısı oda kapasitesini aşamaz; en az 1 yetişkin zorunludur | `CHECK` + `BEFORE INSERT/UPDATE` tetikleyici | `ck_rezervasyon_odasi_yetiskin`, `tg_rezervasyon_odasi_denetim` | T-04a, T-04b |
| İK-05 | 0–6 yaş çocuk ücretsiz, 7–12 yaş çocuk %50 ücretlidir | Saklı fonksiyon + tetikleyici | `fn_konaklama_ucreti_hesapla`, `tg_rezervasyon_odasi_denetim` | T-05a, T-05b |
| İK-06 | Girişe >72 saat kala iptal ücretsiz, ≤72 saat kala ilk gece ücreti kesilir | Saklı prosedür / fonksiyon | `sp_rezervasyon_iptal_et` | T-06a, T-06b |
| İK-07 | Ana rezervasyon iptal edilince tüm alt (grup) rezervasyonları da iptal olur | `AFTER UPDATE` tetikleyici | `tg_grup_rezervasyon_iptal` | T-07a, T-07b |
| İK-08 | Çıkış tarihi giriş tarihinden büyük olmalıdır | `CHECK` | `ck_rezervasyon_odasi_tarih` | T-08a, T-08b |
| İK-09 | Sezon bitiş tarihi başlangıç tarihinden küçük olamaz | `CHECK` | `ck_sezon_tarih`, `ck_sezon_fiyati_tarih` | T-09a, T-09b |
| İK-10 | Rezervasyon kendine bağlanamaz ve grup zincirinde döngü olamaz | `CHECK` + `BEFORE INSERT/UPDATE` tetikleyici | `ck_rezervasyon_kendine_bagli`, `tg_rezervasyon_dongu` | T-10a, T-10b |
| İK-11 | Bakımdaki veya kapalı odaya rezervasyon atanamaz | `BEFORE INSERT/UPDATE` tetikleyici | `tg_rezervasyon_odasi_denetim` | T-11a, T-11b |
| İK-12 | Bireysel misafir ve acente alt tipleri ayrıktır (yanlış alt tipe kayıt engellenir) | `BEFORE INSERT/UPDATE` tetikleyici | `tg_bireysel_misafir_tur`, `tg_acente_tur` | T-12a, T-12b |
| İK-13 | Toplam ödeme fatura genel toplamını aşamaz; ödeme tutarı pozitif olmalıdır | `CHECK` + `BEFORE INSERT/UPDATE` tetikleyici | `ck_odeme_tutar_pozitif`, `tg_odeme_toplam_kontrol` | T-13a, T-13b |
| İK-14 | Ek hizmet, rezervasyonun yapıldığı tesise ait olmalıdır | `BEFORE INSERT/UPDATE` tetikleyici | `tg_rezervasyon_hizmet_kontrol` | T-14a, T-14b |
| İK-15 | Kritik tablolardaki değişiklikler JSONB olarak denetim günlüğüne yazılır | `AFTER INSERT/UPDATE/DELETE` tetikleyici | `tg_denetim_rezervasyon`, `tg_denetim_fatura`, `tg_denetim_odeme` | T-15a, T-15b |
| İK-16 | İptal edilmiş rezervasyona yeni oda veya ek hizmet eklenemez | `BEFORE INSERT` tetikleyici | `tg_rezervasyon_odasi_denetim`, `tg_rezervasyon_hizmet_kontrol` | T-16a, T-16b |
| İK-17 | *(Atanacak Varyasyon Kuralı 1)* | *(Belirlenecek)* | — | T-17a, T-17b |
| İK-18 | *(Atanacak Varyasyon Kuralı 2)* | *(Belirlenecek)* | — | T-18a, T-18b |


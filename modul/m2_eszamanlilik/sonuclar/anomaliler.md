# M2: Anomali deneyleri (PostgreSQL 18.4)

Bu dosyayı `01_anomaliler.py` üretir.

## Özet

| Anomali | READ COMMITTED | REPEATABLE READ | SERIALIZABLE | Engelleyen en düşük düzey |
| :--- | :--- | :--- | :--- | :--- |
| Kayıp güncelleme | **Oluştu** (son fiyat 400.00) | Engellendi (son fiyat 350.00) | Engellendi (son fiyat 350.00) | **REPEATABLE READ** |
| Hayalet okuma | **Oluştu** (ilk okuma 0, ikinci okuma 1) | Engellendi (ilk okuma 0, ikinci okuma 0) | Engellendi (ilk okuma 0, ikinci okuma 0) | **REPEATABLE READ** |
| Yazma çarpıklığı | **Oluştu** (kalan aktif personel 0) | **Oluştu** (kalan aktif personel 0) | Engellendi (kalan aktif personel 1) | **SERIALIZABLE** |

## Kayıp güncelleme

### READ COMMITTED: anomali OLUŞTU (son fiyat 400.00)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `BEGIN ISOLATION LEVEL READ COMMITTED` |  |
| 2 |  | `BEGIN ISOLATION LEVEL READ COMMITTED` |
| 3 | `SELECT birim_fiyat FROM ek_hizmet WHERE hizmet_id = 1` → **300.00** |  |
| 4 |  | `SELECT birim_fiyat FROM ek_hizmet WHERE hizmet_id = 1` → **300.00** |
| 5 | `UPDATE ek_hizmet SET birim_fiyat = 350.00 WHERE hizmet_id = 1` |  |
| 6 | `COMMIT` |  |
| 7 |  | `UPDATE ek_hizmet SET birim_fiyat = 400.00 WHERE hizmet_id = 1` |
| 8 |  | `COMMIT` |

### REPEATABLE READ: engellendi (son fiyat 350.00)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `BEGIN ISOLATION LEVEL REPEATABLE READ` |  |
| 2 |  | `BEGIN ISOLATION LEVEL REPEATABLE READ` |
| 3 | `SELECT birim_fiyat FROM ek_hizmet WHERE hizmet_id = 1` → **300.00** |  |
| 4 |  | `SELECT birim_fiyat FROM ek_hizmet WHERE hizmet_id = 1` → **300.00** |
| 5 | `UPDATE ek_hizmet SET birim_fiyat = 350.00 WHERE hizmet_id = 1` |  |
| 6 | `COMMIT` |  |
| 7 |  | `UPDATE ek_hizmet SET birim_fiyat = 400.00 WHERE hizmet_id = 1` → **HATA 40001:** could not serialize access due to concurrent update; ROLLBACK |

### SERIALIZABLE: engellendi (son fiyat 350.00)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `BEGIN ISOLATION LEVEL SERIALIZABLE` |  |
| 2 |  | `BEGIN ISOLATION LEVEL SERIALIZABLE` |
| 3 | `SELECT birim_fiyat FROM ek_hizmet WHERE hizmet_id = 1` → **300.00** |  |
| 4 |  | `SELECT birim_fiyat FROM ek_hizmet WHERE hizmet_id = 1` → **300.00** |
| 5 | `UPDATE ek_hizmet SET birim_fiyat = 350.00 WHERE hizmet_id = 1` |  |
| 6 | `COMMIT` |  |
| 7 |  | `UPDATE ek_hizmet SET birim_fiyat = 400.00 WHERE hizmet_id = 1` → **HATA 40001:** could not serialize access due to concurrent update; ROLLBACK |

## Hayalet okuma

### READ COMMITTED: anomali OLUŞTU (ilk okuma 0, ikinci okuma 1)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `BEGIN ISOLATION LEVEL READ COMMITTED` |  |
| 2 |  | `BEGIN ISOLATION LEVEL READ COMMITTED` |
| 3 | `SELECT count(*) FROM rezervasyon_odasi WHERE tesis_id = 20 AND giris_tarihi = DATE '2026-12-20'` → **0** |  |
| 4 |  | `INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum) VALUES ('M2-H-READ C', 1, 'ONAYLI') RETURNING rezervasyon_id` → **1172** |
| 5 |  | `INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi) VALUES (1172, 20, '101', '2026-12-20', '2026-12-21', 1)` |
| 6 |  | `COMMIT` |
| 7 | `SELECT count(*) FROM rezervasyon_odasi WHERE tesis_id = 20 AND giris_tarihi = DATE '2026-12-20'` → **1** |  |
| 8 | `COMMIT` |  |

### REPEATABLE READ: engellendi (ilk okuma 0, ikinci okuma 0)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `BEGIN ISOLATION LEVEL REPEATABLE READ` |  |
| 2 |  | `BEGIN ISOLATION LEVEL REPEATABLE READ` |
| 3 | `SELECT count(*) FROM rezervasyon_odasi WHERE tesis_id = 20 AND giris_tarihi = DATE '2026-12-20'` → **0** |  |
| 4 |  | `INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum) VALUES ('M2-H-REPEAT', 1, 'ONAYLI') RETURNING rezervasyon_id` → **1173** |
| 5 |  | `INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi) VALUES (1173, 20, '101', '2026-12-20', '2026-12-21', 1)` |
| 6 |  | `COMMIT` |
| 7 | `SELECT count(*) FROM rezervasyon_odasi WHERE tesis_id = 20 AND giris_tarihi = DATE '2026-12-20'` → **0** |  |
| 8 | `COMMIT` |  |

### SERIALIZABLE: engellendi (ilk okuma 0, ikinci okuma 0)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `BEGIN ISOLATION LEVEL SERIALIZABLE` |  |
| 2 |  | `BEGIN ISOLATION LEVEL SERIALIZABLE` |
| 3 | `SELECT count(*) FROM rezervasyon_odasi WHERE tesis_id = 20 AND giris_tarihi = DATE '2026-12-20'` → **0** |  |
| 4 |  | `INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum) VALUES ('M2-H-SERIAL', 1, 'ONAYLI') RETURNING rezervasyon_id` → **1174** |
| 5 |  | `INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi) VALUES (1174, 20, '101', '2026-12-20', '2026-12-21', 1)` |
| 6 |  | `COMMIT` |
| 7 | `SELECT count(*) FROM rezervasyon_odasi WHERE tesis_id = 20 AND giris_tarihi = DATE '2026-12-20'` → **0** |  |
| 8 | `COMMIT` |  |

## Yazma çarpıklığı

### READ COMMITTED: anomali OLUŞTU (kalan aktif personel 0)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `BEGIN ISOLATION LEVEL READ COMMITTED` |  |
| 2 |  | `BEGIN ISOLATION LEVEL READ COMMITTED` |
| 3 | `SELECT count(*) FROM personel WHERE tesis_id = 1 AND aktif_mi` → **2** |  |
| 4 |  | `SELECT count(*) FROM personel WHERE tesis_id = 1 AND aktif_mi` → **2** |
| 5 | `UPDATE personel SET aktif_mi = false WHERE personel_id = 1` |  |
| 6 |  | `UPDATE personel SET aktif_mi = false WHERE personel_id = 2` |
| 7 | `COMMIT` |  |
| 8 |  | `COMMIT` |

### REPEATABLE READ: anomali OLUŞTU (kalan aktif personel 0)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `BEGIN ISOLATION LEVEL REPEATABLE READ` |  |
| 2 |  | `BEGIN ISOLATION LEVEL REPEATABLE READ` |
| 3 | `SELECT count(*) FROM personel WHERE tesis_id = 1 AND aktif_mi` → **2** |  |
| 4 |  | `SELECT count(*) FROM personel WHERE tesis_id = 1 AND aktif_mi` → **2** |
| 5 | `UPDATE personel SET aktif_mi = false WHERE personel_id = 1` |  |
| 6 |  | `UPDATE personel SET aktif_mi = false WHERE personel_id = 2` |
| 7 | `COMMIT` |  |
| 8 |  | `COMMIT` |

### SERIALIZABLE: engellendi (kalan aktif personel 1)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `BEGIN ISOLATION LEVEL SERIALIZABLE` |  |
| 2 |  | `BEGIN ISOLATION LEVEL SERIALIZABLE` |
| 3 | `SELECT count(*) FROM personel WHERE tesis_id = 1 AND aktif_mi` → **2** |  |
| 4 |  | `SELECT count(*) FROM personel WHERE tesis_id = 1 AND aktif_mi` → **2** |
| 5 | `UPDATE personel SET aktif_mi = false WHERE personel_id = 1` |  |
| 6 |  | `UPDATE personel SET aktif_mi = false WHERE personel_id = 2` |
| 7 | `COMMIT` |  |
| 8 |  | `COMMIT` → **HATA 40001:** could not serialize access due to read/write dependencies among transactions; ROLLBACK |

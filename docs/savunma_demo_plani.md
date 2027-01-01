# Sözlü Savunma — 5 Dakikalık Demo Planı (S7)

**Hazırlayan:** Üye 3 — Nilay Sezin Yalçın (`nilaysezinyalcin-collab`)
**Süre:** 5 dk demo + 10 dk sorular ve canlı değişiklik (Yönerge Bölüm 10)
**Ortam:** Windows PowerShell, PostgreSQL 18.4, proje ana dizini

Demo, asıl `proje_s7` veritabanına dokunmaz; her seferinde sıfırdan kurulan `savunma_demo` veritabanında yapılır.

## 1. Savunmadan önce (süreye dahil değil)

1. `git pull origin main` ile son sürüm alınır.
2. PostgreSQL sunucusunun çalıştığı kontrol edilir.
3. M2 betiği için bir kez `pip install "psycopg[binary]"` çalıştırılır.
4. PowerShell penceresi hazırlanır (ekran paylaşılmadan önce):

```powershell
chcp 65001
$env:PGCLIENTENCODING = "UTF8"
$env:PYTHONIOENCODING = "utf-8"
$env:PGUSER = "postgres"
$env:M2_KAYNAK = "savunma_demo"
$env:PGPASSWORD = Read-Host "Parola"
cls
```

5. Boş demo veritabanı oluşturulur:

```powershell
psql -d postgres -c "DROP DATABASE IF EXISTS savunma_demo"
psql -d postgres -c "CREATE DATABASE savunma_demo"
```

## 2. Demo akışı (hedef: 4 dk 30 sn)

| Zaman | Adım | Gösterilecek sonuç |
| :--- | :--- | :--- |
| 0:00–0:40 | Temiz kurulum (`kur.sql`) | V1–V6 hatasız kurulur, son satır `CREATE PROCEDURE` |
| 0:40–1:20 | Kural testleri | Tüm testler "geçti", son satır `ROLLBACK` |
| 1:20–2:50 | 3 vitrin sorgusu (Q13, Q11, Q10) | Her sorgu için yaklaşık 30 sn |
| 2:50–3:40 | M2: kilitlenme | Ters sırada `40P01`, aynı sırada iki `COMMIT` |
| 3:40–4:30 | M5: artımlı `MERGE` | 1150 → 1151 satır, sonra aynı satır `IPTAL` |
| 4:30–5:00 | Yedek süre | — |

### 2.1 Temiz kurulum

```powershell
psql -d savunma_demo -v ON_ERROR_STOP=1 -f kur.sql
```

**Söylenecek:** Boş veritabanında tek komutla şema, kısıtlar, veriler, görünümler, tetikleyiciler ve M5 yıldız şeması sırayla kuruluyor.

### 2.2 Kural testleri

```powershell
psql -d savunma_demo -v ON_ERROR_STOP=1 -f tests/kural_testleri.sql
```

**Söylenecek:** Olumsuz testler kuralı bilerek bozuyor; veritabanı reddederse test geçiyor. Sonda `ROLLBACK` olduğu için veri değişmiyor.

### 2.3 Vitrin sorguları

```powershell
psql -d savunma_demo -f sorgular/Q13_pencere_aylik_gelir_lag.sql
psql -d savunma_demo -f sorgular/Q11_grup_rezervasyon_recursive.sql
psql -d savunma_demo -f sorgular/Q10_bolme_tum_hizmetleri_alanlar.sql
```

| Sorgu | Teknik | Söylenecek | Gösterilecek |
| :--- | :--- | :--- | :--- |
| Q13 | `LAG` | Her ayın gelirini bir önceki ayla karşılaştırır. | Mayıs 2025: % 135.08 artış |
| Q11 | `WITH RECURSIVE` | Grup rezervasyonlarının ağacını kökten aşağı çıkarır. | `RZ-2026-00004 -> RZ-2026-00005 -> RZ-2026-00007` |
| Q10 | Çift `NOT EXISTS` | Almadığı hizmet olmayan, yani tesisin tüm hizmetlerini alan rezervasyonları bulur. | `RZ-2026-00091`: 3 hizmetin 3'ü |

### 2.4 M2: kilitlenme

```powershell
python modul/m2_eszamanlilik/03_kilitlenme.py
```

**Söylenecek:** İki oturum iki odayı ters sırayla kilitleyince birbirini bekliyor; PostgreSQL birini `40P01` hatasıyla iptal ediyor. Odalar hep aynı sırayla kilitlenince sorun ortadan kalkıyor.

### 2.5 M5: artımlı MERGE

```powershell
psql -d savunma_demo -v ON_ERROR_STOP=1 -f modul/m5_analitik/01_artimli_merge_testi.sql
```

**Söylenecek:** Yeni rezervasyon olgu tablosuna bir satır ekliyor. Rezervasyon iptal edilince yeni satır açılmıyor, aynı satır 4087.50 TL ceza tutarıyla güncelleniyor.

## 3. Aksilik olursa

| Sorun | Çözüm |
| :--- | :--- |
| `Connection refused` | PostgreSQL sunucusu kapalıdır, başlatılır. |
| `password authentication failed` | `$env:PGPASSWORD = Read-Host "Parola"` yeniden çalıştırılır. |
| M2 betiği çalışmıyor | `modul/m2_eszamanlilik/sonuclar/kilitlenme.md` gösterilir. |
| M5 betiği çalışmıyor | `modul/m5_analitik/sonuclar/artimli_merge_testi.txt` gösterilir. |
| Süre yetmiyor | Q10 atlanır, sorular bölümünde gösterilir. |

## 4. Demodan sonra

M2 betiği kendi sonuç dosyasını yeniden yazar. Değişikliğin yanlışlıkla commit edilmemesi için geri alınır:

```powershell
git restore modul/m2_eszamanlilik/sonuclar/kilitlenme.md
```

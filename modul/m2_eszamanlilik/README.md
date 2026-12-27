# M2: İşlemler ve Eşzamanlılık

**Sorumlu:** Üye 1 (berkantaydn). Rapor: `docs/m2_raporu.md` ve `docs/m2_raporu.pdf`

| Dosya | Ne yapar | Çıktısı |
| :--- | :--- | :--- |
| `01_anomaliler.py` | Üç anomaliyi iki oturumla üretir, üç yalıtım düzeyinde dener | `sonuclar/anomaliler.md` |
| `02_kapasite_testi.py` | 20 istemciyle dört yöntemi karşılaştırır | `sonuclar/kapasite_testi.md` |
| `03_kilitlenme.py` | Deadlock üretir, `pg_locks` ile gözler, sıralı kilitle giderir | `sonuclar/kilitlenme.md` |
| `ortak.py` | Bağlantı ve deney veritabanı | — |
| `ara_not.md` | K3 ara notu | — |

## Çalıştırma

Önce ana dizinde `kur.sql` ile `proje_s7` kurulmuş olmalıdır. Sonra bu klasörde:

```bash
pip install "psycopg[binary]"
python 01_anomaliler.py
python 02_kapasite_testi.py
python 03_kilitlenme.py
```

Parola gerekiyorsa önce `PGPASSWORD` ortam değişkenini ayarlayın (PowerShell: `$env:PGPASSWORD = "..."`).

Betikler `proje_s7` üzerinde değişiklik yapmaz: onu şablon alıp `proje_s7_m2` adında bir kopya kurar ve onda çalışır. Kopyalama sırasında `proje_s7`'ye bağlı başka oturum (ör. açık bir psql ya da pgAdmin) olmamalıdır.

"""Aynı odayı 20 istemci aynı anda ister: korumasız, FOR UPDATE, SERIALIZABLE, EXCLUDE.

Çalıştırma: python 02_kapasite_testi.py   ->   sonuclar/kapasite_testi.md

İlk üç yöntemi tek başına görebilmek için deney kopyasında
ex_rezervasyon_odasi_cakisma kısıtı kaldırılır. Dördüncü yöntemde geri konur.
"""
import random
import statistics
import threading
import time

import psycopg

from ortak import RC, SER, baglan, deney_db_kur, surum, yaz

ISTEMCI, TEKRAR, ISTEK = 20, 5, 10
TESIS = 20
BEKLEME = 0.005  # kontrol ile kayıt arasında uygulamanın harcadığı süre (5 ms)
KISIT = """ALTER TABLE rezervasyon_odasi ADD CONSTRAINT ex_rezervasyon_odasi_cakisma
    EXCLUDE USING gist (tesis_id WITH =, oda_no WITH =,
    daterange(giris_tarihi, cikis_tarihi, '[)') WITH &&) WHERE (durum <> 'IPTAL')"""


def rezerve_et(b, oda, giris, gece, kod, yontem):
    """Tek deneme. 'alindi' ya da 'dolu' döndürür; veritabanı hatalarını çağırana bırakır."""
    with b.transaction():
        if yontem == "FOR UPDATE":
            # Oda satırı kilitlenir: aynı odayı isteyen diğerleri burada sıraya girer
            b.execute("SELECT 1 FROM oda WHERE tesis_id = %s AND oda_no = %s FOR UPDATE", (TESIS, oda))
        if yontem != "EXCLUDE":
            dolu = b.execute(
                """SELECT EXISTS (SELECT 1 FROM rezervasyon_odasi
                   WHERE tesis_id = %s AND oda_no = %s AND durum <> 'IPTAL'
                     AND daterange(giris_tarihi, cikis_tarihi, '[)') && daterange(%s::date, %s::date + %s, '[)'))""",
                (TESIS, oda, giris, giris, gece)).fetchone()[0]
            if dolu:
                return "dolu"
        time.sleep(BEKLEME)
        r = b.execute("""INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum)
                         VALUES (%s, 1, 'ONAYLI') RETURNING rezervasyon_id""", (kod,)).fetchone()[0]
        b.execute("""INSERT INTO rezervasyon_odasi
                     (rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi)
                     VALUES (%s, %s, %s, %s::date, %s::date + %s, 1)""", (r, TESIS, oda, giris, giris, gece))
    return "alindi"


def istemci(no, isler, yontem, engel, sayac, kilit):
    yerel = dict(alindi=0, dolu=0, yeniden=0, vazgecti=0)
    rnd = random.Random(no)
    with baglan() as b:
        b.isolation_level = psycopg.IsolationLevel[(SER if yontem == "SERIALIZABLE" else RC).replace(" ", "_")]
        engel.wait()  # hepsi aynı anda başlasın
        for i, (oda, giris, gece) in enumerate(isler):
            for deneme in range(50):
                try:
                    yerel[rezerve_et(b, oda, giris, gece, f"M2-{no}-{i}", yontem)] += 1
                    break
                except (psycopg.errors.SerializationFailure, psycopg.errors.DeadlockDetected):
                    # İşlem baştan denenir; bekleme rastgele ve giderek uzar
                    yerel["yeniden"] += 1
                    time.sleep(rnd.uniform(0, 0.005 * min(2 ** deneme, 16)))
                except psycopg.errors.ExclusionViolation:
                    yerel["dolu"] += 1
                    break
            else:
                yerel["vazgecti"] += 1
    with kilit:
        for k, v in yerel.items():
            sayac[k] += v


def kos(is_listesi, yontem):
    with baglan() as b:  # önceki koşunun kayıtlarını sil
        b.execute("DELETE FROM rezervasyon_odasi WHERE rezervasyon_id IN "
                  "(SELECT rezervasyon_id FROM rezervasyon WHERE rezervasyon_kodu LIKE 'M2-%')")
        b.execute("DELETE FROM rezervasyon WHERE rezervasyon_kodu LIKE 'M2-%'")
    sayac = dict(alindi=0, dolu=0, yeniden=0, vazgecti=0)
    engel, kilit = threading.Barrier(ISTEMCI + 1), threading.Lock()
    th = [threading.Thread(target=istemci, args=(n, is_listesi[n], yontem, engel, sayac, kilit))
          for n in range(ISTEMCI)]
    [t.start() for t in th]
    engel.wait()
    bas = time.perf_counter()
    [t.join() for t in th]
    sayac["ms"] = (time.perf_counter() - bas) * 1000
    with baglan() as b:  # aynı odada kesişen çift sayısı: 0 olmalı
        sayac["cakisma"] = b.execute(
            """SELECT count(*) FROM rezervasyon_odasi x JOIN rezervasyon_odasi y
                 ON x.tesis_id = y.tesis_id AND x.oda_no = y.oda_no
                AND x.rezervasyon_odasi_id < y.rezervasyon_odasi_id
                AND daterange(x.giris_tarihi, x.cikis_tarihi) && daterange(y.giris_tarihi, y.cikis_tarihi)
               WHERE x.tesis_id = %s AND x.durum <> 'IPTAL' AND y.durum <> 'IPTAL'""", (TESIS,)).fetchone()[0]
    return sayac


def senaryo(baslik, is_listesi):
    t = [f"## {baslik}\n",
         "| Yöntem | Alınan | Reddedilen | Çakışan çift | Yeniden deneme | Süre (ms, medyan) | Süre aralığı (ms) |",
         "| :--- | ---: | ---: | ---: | ---: | ---: | :---: |"]
    for y in ("Korumasız", "FOR UPDATE", "SERIALIZABLE", "EXCLUDE"):
        with baglan() as b:
            b.execute("ALTER TABLE rezervasyon_odasi DROP CONSTRAINT IF EXISTS ex_rezervasyon_odasi_cakisma")
            b.execute("DELETE FROM rezervasyon_odasi WHERE rezervasyon_id IN "
                      "(SELECT rezervasyon_id FROM rezervasyon WHERE rezervasyon_kodu LIKE 'M2-%')")
            if y == "EXCLUDE":
                b.execute(KISIT)
        k = [kos(is_listesi, y) for _ in range(TEKRAR)]
        assert not any(x["vazgecti"] for x in k)
        md = lambda a: f"{statistics.median(x[a] for x in k):.0f}"
        t.append(f"| {y} | {md('alindi')} | {md('dolu')} | {md('cakisma')} | {md('yeniden')} | {md('ms')} | "
                 f"{min(x['ms'] for x in k):.0f}–{max(x['ms'] for x in k):.0f} |")
    return t + [""]


deney_db_kur()
with baglan() as b:
    odalar = [r[0] for r in b.execute(
        "SELECT oda_no FROM oda WHERE tesis_id = %s AND durum = 'MUSAIT' ORDER BY oda_no", (TESIS,))]
    b.execute("DELETE FROM rezervasyon_hizmet; DELETE FROM rezervasyon_odasi")  # odalar boş başlasın
rnd = random.Random(2026)
tek = [[(odalar[0], "2026-07-10", 3)] for _ in range(ISTEMCI)]
yuk = [[(rnd.choice(odalar), f"2026-07-{rnd.randint(1, 28):02d}", rnd.randint(1, 3))
        for _ in range(ISTEK)] for _ in range(ISTEMCI)]
yaz("kapasite_testi.md", "\n".join(
    [f"# M2: {ISTEMCI} istemcili oda testi (PostgreSQL {surum()})\n",
     f"Bu dosyayı `02_kapasite_testi.py` üretir. Her satır {TEKRAR} koşunun medyanıdır.\n"]
    + senaryo(f"Senaryo 1: {ISTEMCI} istemci, son oda (oda {odalar[0]}, aynı tarihler)", tek)
    + senaryo(f"Senaryo 2: {ISTEMCI} istemci x {ISTEK} istek, {len(odalar)} oda, Temmuz 2026", yuk)))

"""Kilitlenme (deadlock) üretir, bekleyen kilidi pg_locks ile gösterir, sıralı kilitle giderir.

Çalıştırma: python 03_kilitlenme.py   ->   sonuclar/kilitlenme.md
"""
import threading
import time

import psycopg

from ortak import baglan, deney_db_kur, surum, yaz

KILITLE = "SELECT 1 FROM oda WHERE tesis_id = 20 AND oda_no = %s FOR UPDATE"
IZLE = """
SELECT a.application_name AS oturum, l.locktype, l.mode, l.granted,
       a.wait_event_type || '/' || a.wait_event AS bekledigi,
       (SELECT string_agg(e.application_name, ', ') FROM pg_stat_activity e
         WHERE e.pid = ANY (pg_blocking_pids(a.pid))) AS engelleyen
  FROM pg_locks l JOIN pg_stat_activity a ON a.pid = l.pid
 WHERE a.application_name IN ('Oturum A', 'Oturum B')
   AND l.locktype IN ('transactionid', 'tuple')
 ORDER BY 1, l.granted DESC, 2"""


def dene(sira_a, sira_b, izle=False):
    """İki oturum iki odayı verilen sırayla kilitler. (olaylar, pg_locks satırları) döndürür."""
    olay, goruntu, kilit, bas = [], [], threading.Lock(), time.perf_counter()
    ilk_tamam = threading.Barrier(2)
    ayni_sira = sira_a == sira_b

    def not_al(ad, metin):
        with kilit:
            olay.append((time.perf_counter() - bas, ad, metin))

    def oturum(ad, sira):
        with baglan() as b:
            b.execute(f"SET application_name = '{ad}'")
            try:
                with b.transaction():
                    b.execute(KILITLE, (sira[0],))
                    not_al(ad, f"oda {sira[0]} kilitlendi")
                    if not ayni_sira:
                        ilk_tamam.wait()  # ikisi de ilk odasını almadan devam etme
                    else:
                        time.sleep(0.2)
                    not_al(ad, f"oda {sira[1]} isteniyor")
                    b.execute(KILITLE, (sira[1],))
                    not_al(ad, f"oda {sira[1]} kilitlendi")
                not_al(ad, "COMMIT")
            except psycopg.errors.DeadlockDetected as h:
                not_al(ad, f"HATA {h.sqlstate}: {h.diag.message_primary}; ROLLBACK")
                hata.append(h)

    hata = []
    th = [threading.Thread(target=oturum, args=x) for x in (("Oturum A", sira_a), ("Oturum B", sira_b))]
    [t.start() for t in th]
    if izle:
        time.sleep(0.5)  # deadlock_timeout (1 s) dolmadan bak
        with baglan() as b:
            goruntu = b.execute(IZLE).fetchall()
    [t.join() for t in th]
    return sorted(olay), goruntu, hata


def olay_tablosu(olay):
    return "\n".join(["| Süre (ms) | Oturum | Olay |", "| ---: | :--- | :--- |"]
                     + [f"| {t * 1000:.0f} | {o} | {m} |" for t, o, m in olay])


deney_db_kur()
o1, kilitler, hata = dene(("101", "102"), ("102", "101"), izle=True)
assert len(hata) == 1, "tam bir oturum kurban seçilmeliydi"
o2, _, hata2 = dene(("101", "102"), ("101", "102"))
assert not hata2, "sıralı kilitlemede deadlock olmamalıydı"
goster = lambda v: "—" if v is None else {True: "evet", False: "**hayır**"}.get(v, v)
yaz("kilitlenme.md", "\n".join([
    f"# M2: Kilitlenme deneyi (PostgreSQL {surum()})\n", "Bu dosyayı `03_kilitlenme.py` üretir.\n",
    "## 1. Ters sırayla kilitleme: deadlock\n", olay_tablosu(o1), "",
    "Sunucunun hata mesajı:\n", "```text", f"ERROR:  {hata[0].diag.message_primary}",
    f"DETAIL:  {hata[0].diag.message_detail}", f"HINT:  {hata[0].diag.message_hint}",
    f"CONTEXT:  {hata[0].diag.context}", "```\n",
    "## 2. Beklerken pg_locks görüntüsü\n",
    "| Oturum | Kilit türü | Kip | Verildi mi | Beklediği | Engelleyen |", "| :--- | :--- | :--- | :-: | :--- | :--- |",
    *["| " + " | ".join(goster(v) for v in s) + " |" for s in kilitler], "",
    "## 3. Aynı sırayla kilitleme: deadlock yok\n", olay_tablosu(o2), ""]))

"""M2 betiklerinin ortak parçaları: bağlantı, deney veritabanı, çıktı yazma.

Deneyler asıl veritabanında yapılmaz. Her betik proje_s7'nin bir kopyasını
(proje_s7_m2) kurar ve onun üzerinde çalışır; proje_s7 hiç değişmez.
Bağlantı ayarları PGHOST, PGPORT, PGUSER, PGPASSWORD ortam değişkenlerinden okunur.
"""
import os
from pathlib import Path

import psycopg

os.environ.setdefault("PGHOST", "localhost")
os.environ.setdefault("PGUSER", "postgres")
KAYNAK = os.environ.get("M2_KAYNAK", "proje_s7")
DENEY = "proje_s7_m2"
SONUC = Path(__file__).parent / "sonuclar"

RC, RR, SER = "READ COMMITTED", "REPEATABLE READ", "SERIALIZABLE"


def deney_db_kur():
    """proje_s7'yi şablon alıp temiz bir deney kopyası oluşturur."""
    with psycopg.connect(dbname="postgres", autocommit=True) as b:
        b.execute(f"DROP DATABASE IF EXISTS {DENEY} WITH (FORCE)")
        b.execute(f"CREATE DATABASE {DENEY} TEMPLATE {KAYNAK}")


def baglan():
    # BEGIN/COMMIT komutlarını kendimiz yazdığımız için autocommit açık
    return psycopg.connect(dbname=DENEY, autocommit=True)


def surum():
    with baglan() as b:
        return b.execute("SHOW server_version").fetchone()[0]


def yaz(ad, metin):
    SONUC.mkdir(exist_ok=True)
    (SONUC / ad).write_text(metin, encoding="utf-8")
    print(metin)
    print(f"-> sonuclar/{ad}")

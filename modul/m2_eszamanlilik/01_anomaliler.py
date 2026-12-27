"""Üç eşzamanlılık anomalisini iki oturumla üretir, üç yalıtım düzeyinde dener.

Çalıştırma: python 01_anomaliler.py   ->   sonuclar/anomaliler.md
"""
import psycopg

from ortak import RC, RR, SER, baglan, deney_db_kur, surum, yaz


class Cizelge:
    """İki oturumun adımlarını sırayla çalıştırıp zaman çizelgesi tablosu tutar."""

    def __init__(self, duzey):
        self.duzey, self.a, self.b = duzey, baglan(), baglan()
        self.satir, self.hata = [], None

    def adim(self, oturum, sql, goster=None):
        """SQL'i çalıştırır; serileştirme hatasında oturumu geri alır, None döndürür."""
        b = self.a if oturum == "A" else self.b
        try:
            c = b.execute(sql)
            deger = c.fetchone()[0] if c.description else None
            not_ = f" → **{deger}**" if deger is not None else ""
        except psycopg.errors.SerializationFailure as h:
            deger, self.hata = None, h
            b.execute("ROLLBACK")
            not_ = f" → **HATA {h.sqlstate}:** {h.diag.message_primary}; ROLLBACK"
        metin = f"`{goster or sql}`{not_}"
        self.satir.append((metin, "") if oturum == "A" else ("", metin))
        return deger

    def basla(self):
        for o in "AB":
            self.adim(o, f"BEGIN ISOLATION LEVEL {self.duzey}")

    def bitir(self):
        self.a.close(), self.b.close()
        t = ["| t | Oturum A | Oturum B |", "| :-: | :--- | :--- |"]
        t += [f"| {i} | {a} | {b} |" for i, (a, b) in enumerate(self.satir, 1)]
        return "\n".join(t)


def deger(sql):
    with baglan() as b:
        return b.execute(sql).fetchone()[0]


def kayip_guncelleme(duzey):
    """İki personel aynı hizmet fiyatını okuyup uygulamada hesaplayarak geri yazar."""
    with baglan() as b:
        b.execute("UPDATE ek_hizmet SET birim_fiyat = 300 WHERE hizmet_id = 1")
    c = Cizelge(duzey)
    c.basla()
    oku = "SELECT birim_fiyat FROM ek_hizmet WHERE hizmet_id = 1"
    fa, fb = c.adim("A", oku), c.adim("B", oku)
    c.adim("A", f"UPDATE ek_hizmet SET birim_fiyat = {fa + 50} WHERE hizmet_id = 1")
    c.adim("A", "COMMIT")
    c.adim("B", f"UPDATE ek_hizmet SET birim_fiyat = {fb + 100} WHERE hizmet_id = 1")
    if not c.hata:
        c.adim("B", "COMMIT")
    tablo, son = c.bitir(), deger(oku)
    # Hata yoksa ve sonuç 450 değilse A'nın +50'si kaybolmuştur
    return tablo, (not c.hata and son != 450), f"son fiyat {son}"


def hayalet_okuma(duzey):
    """A aynı raporu iki kez okur; arada B yeni rezervasyon ekler."""
    c = Cizelge(duzey)
    c.basla()
    oku = ("SELECT count(*) FROM rezervasyon_odasi WHERE tesis_id = 20 "
           "AND giris_tarihi = DATE '2026-12-20'")
    ilk = c.adim("A", oku)
    r = c.adim("B", "INSERT INTO rezervasyon (rezervasyon_kodu, misafir_id, durum) "
                    f"VALUES ('M2-H-{duzey[:6]}', 1, 'ONAYLI') RETURNING rezervasyon_id")
    c.adim("B", "INSERT INTO rezervasyon_odasi (rezervasyon_id, tesis_id, oda_no, giris_tarihi, "
                f"cikis_tarihi, yetiskin_sayisi) VALUES ({r}, 20, '101', '2026-12-20', '2026-12-21', 1)")
    c.adim("B", "COMMIT")
    ikinci = c.adim("A", oku)
    c.adim("A", "COMMIT")
    tablo = c.bitir()
    with baglan() as b:  # sonraki düzey için temizle
        b.execute("DELETE FROM rezervasyon_odasi WHERE rezervasyon_id = %s", (r,))
        b.execute("DELETE FROM rezervasyon WHERE rezervasyon_id = %s", (r,))
    return tablo, ilk != ikinci, f"ilk okuma {ilk}, ikinci okuma {ikinci}"


def yazma_carpikligi(duzey):
    """Kural: tesiste en az 1 aktif personel kalmalı. İki kişi aynı anda pasife alınır."""
    with baglan() as b:
        b.execute("UPDATE personel SET aktif_mi = true WHERE tesis_id = 1")
    c = Cizelge(duzey)
    c.basla()
    oku = "SELECT count(*) FROM personel WHERE tesis_id = 1 AND aktif_mi"
    c.adim("A", oku)
    c.adim("B", oku)
    # İkisi de 2 gördü: "ben birini pasife alsam 1 kalır" diye düşünür
    c.adim("A", "UPDATE personel SET aktif_mi = false WHERE personel_id = 1")
    c.adim("B", "UPDATE personel SET aktif_mi = false WHERE personel_id = 2")
    c.adim("A", "COMMIT")
    if not c.hata:
        c.adim("B", "COMMIT")
    tablo, son = c.bitir(), deger(oku)
    return tablo, son < 1, f"kalan aktif personel {son}"


deney_db_kur()
cikti = [f"# M2: Anomali deneyleri (PostgreSQL {surum()})\n",
         "Bu dosyayı `01_anomaliler.py` üretir.\n"]
ozet = ["## Özet\n", "| Anomali | READ COMMITTED | REPEATABLE READ | SERIALIZABLE | Engelleyen en düşük düzey |",
        "| :--- | :--- | :--- | :--- | :--- |"]
for ad, f in [("Kayıp güncelleme", kayip_guncelleme), ("Hayalet okuma", hayalet_okuma),
              ("Yazma çarpıklığı", yazma_carpikligi)]:
    hucre, en_dusuk = [], None
    cikti.append(f"## {ad}\n")
    for d in (RC, RR, SER):
        tablo, oldu, not_ = f(d)
        hucre.append(f"{'**Oluştu**' if oldu else 'Engellendi'} ({not_})")
        if not oldu and not en_dusuk:
            en_dusuk = d
        cikti += [f"### {d}: {'anomali OLUŞTU' if oldu else 'engellendi'} ({not_})\n", tablo, ""]
    ozet.append(f"| {ad} | " + " | ".join(hucre) + f" | **{en_dusuk}** |")
yaz("anomaliler.md", "\n".join(cikti[:2] + ozet + [""] + cikti[2:]))

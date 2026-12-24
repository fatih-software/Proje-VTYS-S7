#!/usr/bin/env python3
"""
YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu
Sentetik Veri Üretim Betiği (Ç6)

Üye 2 (Fatih Ulupınar) tarafından hazırlanmıştır.
Deterministik tohum (seed=202607) kullanarak sql/V3__veri.sql dosyasını üretir.
Tüm kişisel veriler tamamen sentetiktir.
"""

from __future__ import annotations

import json
import random
from datetime import date, datetime, time, timedelta, timezone
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

RNG = random.Random(202607)
TZ_TR = timezone(timedelta(hours=3))

OUT_PATH = Path(__file__).resolve().parent.parent / "sql" / "V3__veri.sql"


def sql_str(val: str | None) -> str:
    if val is None:
        return "NULL"
    return "'" + val.replace("'", "''") + "'"


def sql_num(val: Decimal | int | float | None) -> str:
    if val is None:
        return "NULL"
    return str(val)


def sql_bool(val: bool) -> str:
    return "TRUE" if val else "FALSE"


def sql_date(val: date | None) -> str:
    if val is None:
        return "NULL"
    return f"DATE '{val.isoformat()}'"


def sql_ts(val: datetime | None) -> str:
    if val is None:
        return "NULL"
    return f"TIMESTAMPTZ '{val.isoformat(sep=' ')}'"


def q2(val: Decimal) -> Decimal:
    return val.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def main() -> None:
    lines: list[str] = []
    lines.append("-- YZG3003 VTYS Dönem Projesi — S7: Otel ve Pansiyon Rezervasyonu")
    lines.append("-- V3__veri.sql: Sentetik veri seti (scripts/veri_uret.py tarafından üretildi)")
    lines.append("-- Ana tablolarda >= 20, hareket tablolarında >= 1.000 satır ve uç durumlar içerir.")
    lines.append("")
    lines.append("BEGIN;")
    lines.append("")

    # ------------------------------------------------------------------
    # 1. TESIS (20 kayıt; 20. tesis yeni açılmış, hiç rezervasyonu yok)
    # ------------------------------------------------------------------
    sehirler = [
        ("Antalya", "Muratpaşa", "Lara Caddesi No:12", "07100", "OTEL", 5),
        ("Antalya", "Kaş", "Liman Sokak No:4", "07580", "BUTIK", 4),
        ("Muğla", "Bodrum", "Neyzen Tevfik Cd. No:88", "48400", "OTEL", 5),
        ("Muğla", "Fethiye", "Ölüdeniz Yolu No:25", "48300", "OTEL", 4),
        ("Muğla", "Marmaris", "Kemeraltı Mah. No:19", "48700", "PANSIYON", 3),
        ("İzmir", "Çeşme", "Alaçatı Kemalpaşa Cd. No:7", "35930", "BUTIK", 4),
        ("İzmir", "Urla", "İskele Mah. No:31", "35430", "PANSIYON", 3),
        ("İstanbul", "Beyoğlu", "İstiklal Cd. No:142", "34433", "OTEL", 5),
        ("İstanbul", "Fatih", "Sultanahmet Meydanı No:9", "34122", "BUTIK", 4),
        ("Trabzon", "Çaykara", "Uzungöl Göl Kenarı No:14", "61960", "PANSIYON", 3),
        ("Trabzon", "Ortahisar", "Atatürk Alanı No:50", "61040", "OTEL", 4),
        ("Rize", "Çamlıhemşin", "Ayder Yaylası No:6", "53780", "PANSIYON", 3),
        ("Nevşehir", "Ürgüp", "Temenni Mah. No:22", "50400", "BUTIK", 5),
        ("Nevşehir", "Göreme", "Müze Caddesi No:11", "50180", "BUTIK", 4),
        ("Çanakkale", "Bozcaada", "Cumhuriyet Mah. No:3", "17680", "PANSIYON", 3),
        ("Balıkesir", "Ayvalık", "Cunda Sahil No:18", "10405", "BUTIK", 4),
        ("Bursa", "Osmangazi", "Uludağ Yolu 5. Km", "16050", "OTEL", 5),
        ("Sakarya", "Sapanca", "Göl Kenarı Bulvarı No:40", "54600", "OTEL", 4),
        ("Aydın", "Kuşadası", "Kadınlar Denizi No:77", "09400", "OTEL", 4),
        ("Artvin", "Şavşat", "Karagöl Yolu No:1", "08700", "PANSIYON", 3),  # Uç durum: rezervasyonsuz
    ]
    tesis_adlari = [
        "Akdeniz Yıldızı Otel", "Kaş Mavisi Butik", "Ege Rüzgarı Resort",
        "Ölüdeniz Panorama Otel", "Marmaris Liman Pansiyon", "Alaçatı Taş Konak",
        "Urla Bağ Pansiyon", "Pera Saray Otel", "Suriçi Konaklama",
        "Uzungöl Sedir Pansiyon", "Karadeniz İncisi Otel", "Ayder Bulut Pansiyon",
        "Kapadokya Kaya Suit", "Göreme Vadi Butik", "Bozcaada Rüzgar Pansiyon",
        "Cunda Zeytin Butik", "Uludağ Zirve Otel", "Sapanca Doğa Resort",
        "Kuşadası Güneş Otel", "Şavşat Yayla Pansiyon",
    ]

    lines.append("-- 1. TESIS (20 kayıt)")
    for idx, ((il, ilce, sokak, pk, tur, yildiz), ad) in enumerate(zip(sehirler, tesis_adlari), start=1):
        lines.append(
            "INSERT INTO tesis (tesis_id, ad, tesis_turu, yildiz_sayisi, il, ilce, mahalle_sokak, posta_kodu, giris_saati, cikis_saati, aktif_mi) "
            f"OVERRIDING SYSTEM VALUE VALUES ({idx}, {sql_str(ad)}, {sql_str(tur)}, {yildiz}, {sql_str(il)}, {sql_str(ilce)}, {sql_str(sokak)}, {sql_str(pk)}, TIME '14:00:00', TIME '11:00:00', TRUE);"
        )
    lines.append("")

    # ------------------------------------------------------------------
    # 2. ODA_TIPI (60 kayıt: her tesiste 3 oda tipi)
    # ------------------------------------------------------------------
    tip_sablonlari = [
        ("Standart Oda", 2, 24, {"klima": True, "balkon": False, "deniz_manzara": False, "wifi": True}),
        ("Aile Odası", 4, 42, {"klima": True, "balkon": True, "deniz_manzara": False, "wifi": True}),
        ("Suit Oda", 3, 55, {"klima": True, "balkon": True, "deniz_manzara": True, "wifi": True, "jakuzi": True}),
    ]
    oda_tipleri: list[tuple[int, int, str, int]] = []  # (oda_tipi_id, tesis_id, ad, kapasite)
    lines.append("-- 2. ODA_TIPI (60 kayıt)")
    ot_id = 0
    for t_id in range(1, 21):
        for tip_ad, kap, m2, oz in tip_sablonlari:
            ot_id += 1
            oda_tipleri.append((ot_id, t_id, tip_ad, kap))
            oz_json = json.dumps(oz, ensure_ascii=False)
            lines.append(
                "INSERT INTO oda_tipi (oda_tipi_id, tesis_id, ad, kapasite, metrekare, ozellikler) "
                f"OVERRIDING SYSTEM VALUE VALUES ({ot_id}, {t_id}, {sql_str(tip_ad)}, {kap}, {m2}, {sql_str(oz_json)}::jsonb);"
            )
    lines.append("")

    # ------------------------------------------------------------------
    # 3. ODA (180 kayıt: her oda tipinde 3 oda; zayıf varlık bileşik PK)
    # ------------------------------------------------------------------
    # Her tesiste 9 oda: 101-103 (Standart), 201-203 (Aile), 301-303 (Suit)
    odalar_by_tesis: dict[int, list[tuple[str, int, int, str]]] = {}
    lines.append("-- 3. ODA (180 kayıt; birkaç oda BAKIMDA/KAPALI uç durumu içerir)")
    for ot_id_val, t_id, tip_ad, kap in oda_tipleri:
        kat = 1 if "Standart" in tip_ad else (2 if "Aile" in tip_ad else 3)
        for sira in range(1, 4):
            oda_no = f"{kat}0{sira}"
            # Uç durum: birkaç oda bakımda veya kapalı (İK-11 testi için)
            if t_id in (1, 2) and oda_no == "303":
                durum = "BAKIMDA"
            elif t_id == 3 and oda_no == "303":
                durum = "KAPALI"
            else:
                durum = "MUSAIT"
            odalar_by_tesis.setdefault(t_id, []).append((oda_no, ot_id_val, kap, durum))
            lines.append(
                "INSERT INTO oda (tesis_id, oda_no, oda_tipi_id, kat, durum) "
                f"VALUES ({t_id}, {sql_str(oda_no)}, {ot_id_val}, {kat}, {sql_str(durum)});"
            )
    lines.append("")

    # ------------------------------------------------------------------
    # 4. SEZON & 5. SEZON_FIYATI (2025-01-01 .. 2026-12-31 tam kaplama, çakışmasız)
    # ------------------------------------------------------------------
    sezon_donemleri = [
        ("2025 Kış Sezonu", date(2025, 1, 1), date(2025, 4, 30), Decimal("1.00")),
        ("2025 Yaz Sezonu", date(2025, 5, 1), date(2025, 9, 30), Decimal("1.65")),
        ("2025 Sonbahar Sezonu", date(2025, 10, 1), date(2025, 12, 31), Decimal("1.15")),
        ("2026 Kış Sezonu", date(2026, 1, 1), date(2026, 4, 30), Decimal("1.10")),
        ("2026 Yaz Sezonu", date(2026, 5, 1), date(2026, 9, 30), Decimal("1.80")),
        ("2026 Sonbahar Sezonu", date(2026, 10, 1), date(2026, 12, 31), Decimal("1.25")),
    ]
    # tesis -> [(sezon_id, bas, bit, carpan)]
    sezon_by_tesis: dict[int, list[tuple[int, date, date, Decimal]]] = {}
    lines.append("-- 4. SEZON (120 kayıt: 20 tesis × 6 çakışmasız dönem)")
    s_id = 0
    for t_id in range(1, 21):
        for s_ad, bas, bit, carpan in sezon_donemleri:
            s_id += 1
            sezon_by_tesis.setdefault(t_id, []).append((s_id, bas, bit, carpan))
            lines.append(
                "INSERT INTO sezon (sezon_id, tesis_id, ad, baslangic_tarihi, bitis_tarihi) "
                f"OVERRIDING SYSTEM VALUE VALUES ({s_id}, {t_id}, {sql_str(s_ad)}, {sql_date(bas)}, {sql_date(bit)});"
            )
    lines.append("")

    # oda_tipi_id -> [(bas, bit, gecelik_fiyat)]
    fiyat_haritasi: dict[int, list[tuple[date, date, Decimal]]] = {}
    lines.append("-- 5. SEZON_FIYATI (360 kayıt: 60 oda tipi × 6 sezon, çakışmasız)")
    sf_id = 0
    for ot_id_val, t_id, tip_ad, kap in oda_tipleri:
        baz = Decimal("1500.00") if "Standart" in tip_ad else (Decimal("2400.00") if "Aile" in tip_ad else Decimal("3600.00"))
        # Tesis yıldızına göre hafif fark
        yildiz = sehirler[t_id - 1][5]
        baz = q2(baz * (Decimal("0.85") + Decimal("0.08") * yildiz))
        for sez_id, bas, bit, carpan in sezon_by_tesis[t_id]:
            sf_id += 1
            fiyat = q2(baz * carpan)
            fiyat_haritasi.setdefault(ot_id_val, []).append((bas, bit, fiyat))
            lines.append(
                "INSERT INTO sezon_fiyati (sezon_fiyati_id, oda_tipi_id, sezon_id, baslangic_tarihi, bitis_tarihi, gecelik_fiyat) "
                f"OVERRIDING SYSTEM VALUE VALUES ({sf_id}, {ot_id_val}, {sez_id}, {sql_date(bas)}, {sql_date(bit)}, {sql_num(fiyat)});"
            )
    lines.append("")

    def gecelik_fiyat_bul(oda_tipi_id: int, gun: date) -> Decimal:
        for bas, bit, fiyat in fiyat_haritasi[oda_tipi_id]:
            if bas <= gun <= bit:
                return fiyat
        raise ValueError(f"Fiyat bulunamadı: oda_tipi={oda_tipi_id}, gun={gun}")

    def konaklama_ucreti_hesapla(
        oda_tipi_id: int,
        giris: date,
        cikis: date,
        yetiskin: int,
        cocuk_7_12: int,
    ) -> tuple[Decimal, Decimal]:
        """(toplam_tutar, ilk_gece_tutari) döner. 0-6 yaş ücretsiz, 7-12 yaş %50."""
        kisi_carpani = Decimal(yetiskin) + Decimal("0.5") * Decimal(cocuk_7_12)
        toplam = Decimal("0.00")
        ilk_gece = Decimal("0.00")
        gun = giris
        while gun < cikis:
            gf = gecelik_fiyat_bul(oda_tipi_id, gun)
            gece_tutar = q2(gf * kisi_carpani)
            if gun == giris:
                ilk_gece = gece_tutar
            toplam += gece_tutar
            gun += timedelta(days=1)
        return q2(toplam), q2(ilk_gece)

    # ------------------------------------------------------------------
    # 6. MISAFIR (150 kayıt: 120 BIREYSEL + 30 ACENTE; son 10'u rezervasyonsuz)
    # ------------------------------------------------------------------
    adlar = [
        "Deniz", "Ege", "Mert", "Zeynep", "Elif", "Kerem", "Selin", "Burak",
        "Defne", "Kaan", "Irmak", "Arda", "Ceren", "Emre", "Nehir", "Yusuf",
        "Ece", "Can", "Derya", "Ozan", "Sude", "Tolga", "İrem", "Barış",
    ]
    soyadlar = [
        "Yılmaz", "Kaya", "Demir", "Çelik", "Şahin", "Yıldız", "Aydın", "Öztürk",
        "Arslan", "Doğan", "Kılıç", "Aslan", "Çetin", "Kara", "Koç", "Kurt",
        "Özkan", "Şimşek", "Polat", "Korkmaz",
    ]
    ulkeler = ["Türkiye", "Türkiye", "Türkiye", "Almanya", "Hollanda", "İngiltere", "Fransa"]

    lines.append("-- 6. MISAFIR, 7. BIREYSEL_MISAFIR, 8. ACENTE, 9. MISAFIR_TELEFON (150 misafir)")
    for m_id in range(1, 151):
        tur = "BIREYSEL" if m_id <= 120 else "ACENTE"
        ulke = RNG.choice(ulkeler)
        eposta = f"misafir{m_id:03d}@ornek-sentetik.test"
        kayit_ts = datetime(2025, 1, 1, 9, 0, tzinfo=TZ_TR) + timedelta(days=m_id % 120, hours=m_id % 12)
        lines.append(
            "INSERT INTO misafir (misafir_id, misafir_turu, eposta, ulke, kayit_zamani) "
            f"OVERRIDING SYSTEM VALUE VALUES ({m_id}, {sql_str(tur)}, {sql_str(eposta)}, {sql_str(ulke)}, {sql_ts(kayit_ts)});"
        )
        if tur == "BIREYSEL":
            ad = adlar[(m_id - 1) % len(adlar)]
            soyad = soyadlar[(m_id * 3) % len(soyadlar)]
            kimlik = f"1000000{m_id:04d}"  # Tamamen sentetik 11 haneli no
            dogum = date(1968 + (m_id % 35), 1 + (m_id % 12), 1 + (m_id % 27))
            lines.append(
                "INSERT INTO bireysel_misafir (misafir_id, ad, soyad, kimlik_no, dogum_tarihi) "
                f"VALUES ({m_id}, {sql_str(ad)}, {sql_str(soyad)}, {sql_str(kimlik)}, {sql_date(dogum)});"
            )
        else:
            ac_no = m_id - 120
            unvan = f"Sentetik Turizm Acente {ac_no:02d} Ltd."
            vergi = f"900000{ac_no:04d}"
            tursab = f"TRS-{2000 + ac_no}"
            komisyon = Decimal(str(8 + (ac_no % 8)))
            lines.append(
                "INSERT INTO acente (misafir_id, unvan, vergi_no, tursab_belge_no, komisyon_orani) "
                f"VALUES ({m_id}, {sql_str(unvan)}, {sql_str(vergi)}, {sql_str(tursab)}, {sql_num(komisyon)});"
            )
        # Çok değerli nitelik: telefonlar (1 veya 2 telefon)
        tel1 = f"+90500000{m_id:04d}"
        lines.append(
            "INSERT INTO misafir_telefon (misafir_id, telefon_no, telefon_turu) "
            f"VALUES ({m_id}, {sql_str(tel1)}, 'CEP');"
        )
        if m_id % 3 == 0:
            tel2 = f"+90212000{m_id:04d}"
            lines.append(
                "INSERT INTO misafir_telefon (misafir_id, telefon_no, telefon_turu) "
                f"VALUES ({m_id}, {sql_str(tel2)}, 'IS');"
            )
    lines.append("")

    # ------------------------------------------------------------------
    # 10. PERSONEL (40 kayıt: her tesiste 2 personel)
    # ------------------------------------------------------------------
    personel_by_tesis: dict[int, list[int]] = {}
    lines.append("-- 10. PERSONEL (40 kayıt)")
    p_id = 0
    for t_id in range(1, 21):
        for sira, gorev in enumerate(("RESEPSIYON", "YONETICI"), start=1):
            p_id += 1
            personel_by_tesis.setdefault(t_id, []).append(p_id)
            ad = adlar[(p_id + 5) % len(adlar)]
            soyad = soyadlar[(p_id + 2) % len(soyadlar)]
            eposta = f"personel{p_id:02d}@tesis{t_id:02d}.test"
            ise_giris = date(2021 + (p_id % 4), 1 + (p_id % 12), 10)
            lines.append(
                "INSERT INTO personel (personel_id, tesis_id, ad, soyad, gorev, eposta, ise_giris_tarihi, aktif_mi) "
                f"OVERRIDING SYSTEM VALUE VALUES ({p_id}, {t_id}, {sql_str(ad)}, {sql_str(soyad)}, {sql_str(gorev)}, {sql_str(eposta)}, {sql_date(ise_giris)}, TRUE);"
            )
    lines.append("")

    # ------------------------------------------------------------------
    # 11. EK_HIZMET (60 kayıt: her tesiste 3 hizmet; son tesistekiler hiç kullanılmamış)
    # ------------------------------------------------------------------
    hizmet_sablon = [
        ("Açık Büfe Kahvaltı", "YEME_ICME", Decimal("350.00")),
        ("Spa ve Hamam Paketi", "SAGLIK", Decimal("950.00")),
        ("Havaalanı VIP Transfer", "ULASIM", Decimal("1200.00")),
    ]
    hizmet_by_tesis: dict[int, list[tuple[int, Decimal]]] = {}
    lines.append("-- 11. EK_HIZMET (60 kayıt)")
    h_id = 0
    for t_id in range(1, 21):
        for h_ad, kat, bf in hizmet_sablon:
            h_id += 1
            fiyat = q2(bf * (Decimal("0.90") + Decimal("0.04") * (t_id % 5)))
            hizmet_by_tesis.setdefault(t_id, []).append((h_id, fiyat))
            lines.append(
                "INSERT INTO ek_hizmet (hizmet_id, tesis_id, ad, kategori, birim_fiyat, aktif_mi) "
                f"OVERRIDING SYSTEM VALUE VALUES ({h_id}, {t_id}, {sql_str(h_ad)}, {sql_str(kat)}, {sql_num(fiyat)}, TRUE);"
            )
    lines.append("")

    # ------------------------------------------------------------------
    # 12. REZERVASYON (1.100+), 13. REZERVASYON_ODASI (1.200+),
    # 14. REZERVASYON_HIZMET (1.100+), 15. FATURA, 16. ODEME (1.100+)
    # ------------------------------------------------------------------
    # Çakışmasız oda takvimi: (tesis_id, oda_no) -> list[(giris, cikis)]
    oda_takvim: dict[tuple[int, str], list[tuple[date, date]]] = {}

    def oda_musait_mi(t_id: int, oda_no: str, giris: date, cikis: date) -> bool:
        for g, c in oda_takvim.get((t_id, oda_no), []):
            if giris < c and g < cikis:  # [giris, cikis) yarı-açık çakışma
                return False
        return True

    def oda_ayir(t_id: int, oda_no: str, giris: date, cikis: date) -> None:
        oda_takvim.setdefault((t_id, oda_no), []).append((giris, cikis))

    rez_lines: list[str] = []
    rez_oda_lines: list[str] = []
    rez_hiz_lines: list[str] = []
    fatura_lines: list[str] = []
    odeme_lines: list[str] = []

    rez_id = 0
    ro_id = 0
    rh_id = 0
    fat_id = 0
    odm_id = 0

    # Aktif tesisler: 1..19 (20. tesis rezervasyonsuz uç durum)
    # Aktif misafirler: 1..140 (141..150 rezervasyonsuz uç durum)

    # --- ÖZEL UÇ DURUM BLOKLARI (İlk 20 rezervasyon) ---
    # A) Sınır tarihli arka arkaya rezervasyon (aynı oda çıkış günü yeni giriş: 2026-06-10 -> 2026-06-15 ve 2026-06-15 -> 2026-06-20)
    # B) İki sezonu kesen konaklama (2026-04-28 -> 2026-05-03: Kış + Yaz)
    # C) 3 düzeyli grup rezervasyonu (Ana -> Alt -> Alt-Alt, WITH RECURSIVE için)
    # D) Bir tesisin TÜM 3 ek hizmetini alan rezervasyonlar (Bölme sorgusu için)

    ozel_senaryolar = [
        # (t_id, oda_idx, giris, cikis, misafir_id, ana_rez_ref, durum, not_txt, tum_hizmetler)
        (1, 0, date(2026, 6, 10), date(2026, 6, 15), 1, None, "CIKIS_YAPILDI", "Sınır testi: ilk konaklama", True),
        (1, 0, date(2026, 6, 15), date(2026, 6, 20), 2, None, "CIKIS_YAPILDI", "Sınır testi: aynı gün giriş", True),
        (1, 1, date(2026, 4, 28), date(2026, 5, 3), 3, None, "CIKIS_YAPILDI", "Sezon geçişi: Kış-Yaz", True),
        # Grup rezervasyonu ağacı (3 düzeyli: rez_id 4 -> 5, 6; 5 -> 7)
        (2, 0, date(2026, 7, 1), date(2026, 7, 5), 121, None, "CIKIS_YAPILDI", "Grup Ana Rezervasyon (Acente)", True),
        (2, 1, date(2026, 7, 1), date(2026, 7, 5), 121, 4, "CIKIS_YAPILDI", "Grup Alt Rezervasyon 1", False),
        (2, 2, date(2026, 7, 1), date(2026, 7, 5), 121, 4, "CIKIS_YAPILDI", "Grup Alt Rezervasyon 2", False),
        (2, 3, date(2026, 7, 2), date(2026, 7, 5), 121, 5, "CIKIS_YAPILDI", "Grup Alt-Alt Rezervasyon (3. düzey)", False),
        # İptal edilmiş grup rezervasyonu (Ana iptal -> altlar da iptal)
        (3, 0, date(2026, 8, 10), date(2026, 8, 14), 122, None, "IPTAL", "İptal edilen grup ana", False),
        (3, 1, date(2026, 8, 10), date(2026, 8, 14), 122, 8, "IPTAL", "İptal edilen grup alt", False),
    ]

    def rezervasyon_ekle(
        t_id: int,
        oda_bilgi: tuple[str, int, int, str],
        giris: date,
        cikis: date,
        misafir_id: int,
        ana_rez_id: int | None,
        durum: str,
        not_txt: str | None,
        tum_hizmetler: bool = False,
        online_mi: bool = False,
    ) -> None:
        nonlocal rez_id, ro_id, rh_id, fat_id, odm_id
        oda_no, ot_id_val, kap, _ = oda_bilgi
        rez_id += 1
        rez_kodu = f"RZ-{giris.year}-{rez_id:05d}"
        pers_id = None if online_mi else RNG.choice(personel_by_tesis[t_id])

        # Kişi sayıları kapasite dahilinde
        yetiskin = min(kap, RNG.choice([1, 2, 2]))
        kalan = kap - yetiskin
        cocuk_0_6 = 1 if (kalan >= 1 and rez_id % 5 == 0) else 0
        cocuk_7_12 = 1 if (kalan - cocuk_0_6 >= 1 and rez_id % 4 == 0) else 0

        kon_tutar, ilk_gece = konaklama_ucreti_hesapla(ot_id_val, giris, cikis, yetiskin, cocuk_7_12)

        olusturma_ts = datetime.combine(giris - timedelta(days=RNG.randint(5, 40)), time(10, 30), tzinfo=TZ_TR)
        iptal_ts = None
        ceza = Decimal("0.00")
        ro_durum = "AKTIF"

        if durum == "IPTAL":
            ro_durum = "IPTAL"
            # Yarısı >72 saat (ücretsiz), yarısı <=72 saat (ilk gece cezası)
            if rez_id % 2 == 0:
                iptal_ts = datetime.combine(giris, time(14, 0), tzinfo=TZ_TR) - timedelta(hours=96)
                ceza = Decimal("0.00")
            else:
                iptal_ts = datetime.combine(giris, time(14, 0), tzinfo=TZ_TR) - timedelta(hours=36)
                ceza = ilk_gece
        else:
            oda_ayir(t_id, oda_no, giris, cikis)

        rez_lines.append(
            "INSERT INTO rezervasyon (rezervasyon_id, rezervasyon_kodu, misafir_id, personel_id, ana_rezervasyon_id, durum, olusturma_zamani, iptal_zamani, iptal_ceza_tutari, notlar) "
            f"OVERRIDING SYSTEM VALUE VALUES ({rez_id}, {sql_str(rez_kodu)}, {misafir_id}, {sql_num(pers_id)}, {sql_num(ana_rez_id)}, {sql_str(durum)}, {sql_ts(olusturma_ts)}, {sql_ts(iptal_ts)}, {sql_num(ceza)}, {sql_str(not_txt)});"
        )

        ro_id += 1
        rez_oda_lines.append(
            "INSERT INTO rezervasyon_odasi (rezervasyon_odasi_id, rezervasyon_id, tesis_id, oda_no, giris_tarihi, cikis_tarihi, yetiskin_sayisi, cocuk_0_6_sayisi, cocuk_7_12_sayisi, konaklama_tutari, durum) "
            f"OVERRIDING SYSTEM VALUE VALUES ({ro_id}, {rez_id}, {t_id}, {sql_str(oda_no)}, {sql_date(giris)}, {sql_date(cikis)}, {yetiskin}, {cocuk_0_6}, {cocuk_7_12}, {sql_num(kon_tutar)}, {sql_str(ro_durum)});"
        )

        # Ek hizmetler (iptal olmayanlara)
        hizmet_top = Decimal("0.00")
        if durum != "IPTAL":
            tesis_hizmetleri = hizmet_by_tesis[t_id]
            if tum_hizmetler:
                secilenler = tesis_hizmetleri
            else:
                adet_h = RNG.choices([0, 1, 2], weights=[25, 50, 25], k=1)[0]
                secilenler = RNG.sample(tesis_hizmetleri, k=adet_h)
            for idx_h, (hid, bf) in enumerate(secilenler):
                rh_id += 1
                adet = RNG.randint(1, 3)
                satir_top = q2(bf * adet)
                hizmet_top += satir_top
                h_ts = datetime.combine(giris, time(15 + idx_h, 0), tzinfo=TZ_TR)
                rez_hiz_lines.append(
                    "INSERT INTO rezervasyon_hizmet (rezervasyon_hizmet_id, rezervasyon_id, hizmet_id, hizmet_zamani, adet, birim_fiyat, toplam_tutar) "
                    f"OVERRIDING SYSTEM VALUE VALUES ({rh_id}, {rez_id}, {hid}, {sql_ts(h_ts)}, {adet}, {sql_num(bf)}, {sql_num(satir_top)});"
                )

        # Fatura & Ödeme
        if durum != "IPTAL" or ceza > 0:
            fat_id += 1
            fatura_no = f"FTR-{giris.year}-{fat_id:05d}"
            kon_f = Decimal("0.00") if durum == "IPTAL" else kon_tutar
            ara_top = kon_f + hizmet_top + ceza
            kdv_orani = Decimal("10.00")
            genel_top = q2(ara_top * (Decimal("1.00") + kdv_orani / Decimal("100.00")))
            duz_ts = datetime.combine(giris if durum != "IPTAL" else iptal_ts.date(), time(18, 0), tzinfo=TZ_TR)

            # Ödeme durumu çeşitliliği
            if durum in ("CIKIS_YAPILDI", "GIRIS_YAPILDI"):
                if fat_id % 15 == 0:
                    f_durum = "KISMI_ODENDI"
                    odeme_listesi = [q2(genel_top * Decimal("0.50"))]
                elif fat_id % 7 == 0:
                    f_durum = "ODENDI"
                    ilk = q2(genel_top * Decimal("0.40"))
                    odeme_listesi = [ilk, q2(genel_top - ilk)]
                else:
                    f_durum = "ODENDI"
                    odeme_listesi = [genel_top]
            elif durum == "IPTAL":
                f_durum = "ODENDI"
                odeme_listesi = [genel_top]
            else:
                if fat_id % 3 == 0:
                    f_durum = "ACIK"
                    odeme_listesi = []
                else:
                    f_durum = "KISMI_ODENDI"
                    odeme_listesi = [q2(genel_top * Decimal("0.30"))]

            fatura_lines.append(
                "INSERT INTO fatura (fatura_id, fatura_no, rezervasyon_id, duzenleme_zamani, konaklama_toplam, hizmet_toplam, ceza_toplam, kdv_orani, genel_toplam, durum) "
                f"OVERRIDING SYSTEM VALUE VALUES ({fat_id}, {sql_str(fatura_no)}, {rez_id}, {sql_ts(duz_ts)}, {sql_num(kon_f)}, {sql_num(hizmet_top)}, {sql_num(ceza)}, {sql_num(kdv_orani)}, {sql_num(genel_top)}, {sql_str(f_durum)});"
            )

            for o_idx, o_tutar in enumerate(odeme_listesi):
                if o_tutar <= 0:
                    continue
                odm_id += 1
                yontem = RNG.choice(["KREDI_KARTI", "HAVALE", "NAKIT"])
                ref = None if yontem == "NAKIT" else f"REF-{fat_id:05d}-{o_idx + 1}"
                o_pers = RNG.choice(personel_by_tesis[t_id])
                o_ts = duz_ts + timedelta(hours=2 + o_idx * 24)
                odeme_lines.append(
                    "INSERT INTO odeme (odeme_id, fatura_id, personel_id, odeme_zamani, tutar, yontem, referans_no) "
                    f"OVERRIDING SYSTEM VALUE VALUES ({odm_id}, {fat_id}, {o_pers}, {sql_ts(o_ts)}, {sql_num(o_tutar)}, {sql_str(yontem)}, {sql_str(ref)});"
                )

    # Özel senaryoları ekle
    for t_id, o_idx, g, c, m_id, ana_id, dur, not_t, tum_h in ozel_senaryolar:
        oda_b = odalar_by_tesis[t_id][o_idx]
        rezervasyon_ekle(t_id, oda_b, g, c, m_id, ana_id, dur, not_t, tum_h, online_mi=False)

    # --- 1.150+ NORMAL REZERVASYON (2025-01-05 .. 2026-12-20) ---
    hedef_rez = 1150
    deneme = 0
    # Mevsimsel ağırlıklı ay seçimi (yaz ayları yoğun)
    ay_agirlik = [5, 5, 6, 8, 12, 16, 20, 20, 14, 9, 6, 7]
    grup_ana_ids: list[int] = [4]

    while rez_id < hedef_rez and deneme < 30000:
        deneme += 1
        t_id = RNG.randint(1, 19)
        musait_odalar = [o for o in odalar_by_tesis[t_id] if o[3] == "MUSAIT"]
        oda_b = RNG.choice(musait_odalar)

        yil = RNG.choices([2025, 2026], weights=[45, 55], k=1)[0]
        ay = RNG.choices(range(1, 13), weights=ay_agirlik, k=1)[0]
        gun = RNG.randint(1, 24)
        giris = date(yil, ay, gun)
        gece = RNG.choices([1, 2, 3, 4, 5, 7], weights=[15, 25, 25, 15, 12, 8], k=1)[0]
        cikis = giris + timedelta(days=gece)
        if cikis > date(2026, 12, 31):
            continue

        if not oda_musait_mi(t_id, oda_b[0], giris, cikis):
            continue

        # Durum belirleme (referans tarih: 2026-12-24)
        if RNG.random() < 0.12:
            durum = "IPTAL"
        elif cikis < date(2026, 12, 24):
            durum = "CIKIS_YAPILDI"
        elif giris <= date(2026, 12, 24) <= cikis:
            durum = "GIRIS_YAPILDI"
        else:
            durum = RNG.choice(["ONAYLI", "BEKLEMEDE"])

        misafir_id = RNG.randint(1, 140)
        online_mi = (rez_id % 6 == 0)
        not_txt = None if (rez_id % 3 != 0) else RNG.choice(["Geç giriş yapılacak", "Yüksek kat tercih", "Bebek yatağı istendi", "Erken kahvaltı"])

        # %4 ihtimalle grup alt rezervasyonu yap (acente misafirleri için)
        ana_id = None
        if misafir_id > 120 and grup_ana_ids and (rez_id % 25 == 0) and durum != "IPTAL":
            ana_id = RNG.choice(grup_ana_ids)

        rezervasyon_ekle(
            t_id=t_id,
            oda_bilgi=oda_b,
            giris=giris,
            cikis=cikis,
            misafir_id=misafir_id,
            ana_rez_id=ana_id,
            durum=durum,
            not_txt=not_txt,
            tum_hizmetler=(rez_id % 90 == 0),
            online_mi=online_mi,
        )
        if misafir_id > 120 and ana_id is None and durum != "IPTAL" and len(grup_ana_ids) < 15:
            grup_ana_ids.append(rez_id)

    lines.append(f"-- 12. REZERVASYON ({len(rez_lines)} kayıt)")
    lines.extend(rez_lines)
    lines.append("")
    lines.append(f"-- 13. REZERVASYON_ODASI ({len(rez_oda_lines)} kayıt)")
    lines.extend(rez_oda_lines)
    lines.append("")
    lines.append(f"-- 14. REZERVASYON_HIZMET ({len(rez_hiz_lines)} kayıt)")
    lines.extend(rez_hiz_lines)
    lines.append("")
    lines.append(f"-- 15. FATURA ({len(fatura_lines)} kayıt)")
    lines.extend(fatura_lines)
    lines.append("")
    lines.append(f"-- 16. ODEME ({len(odeme_lines)} kayıt)")
    lines.extend(odeme_lines)
    lines.append("")

    # Identity dizilerini senkronize et
    lines.append("-- IDENTITY dizilerini son ID'ye senkronize et")
    seq_tablolar = [
        ("tesis", "tesis_id"),
        ("oda_tipi", "oda_tipi_id"),
        ("sezon", "sezon_id"),
        ("sezon_fiyati", "sezon_fiyati_id"),
        ("misafir", "misafir_id"),
        ("personel", "personel_id"),
        ("ek_hizmet", "hizmet_id"),
        ("rezervasyon", "rezervasyon_id"),
        ("rezervasyon_odasi", "rezervasyon_odasi_id"),
        ("rezervasyon_hizmet", "rezervasyon_hizmet_id"),
        ("fatura", "fatura_id"),
        ("odeme", "odeme_id"),
    ]
    for tbl, col in seq_tablolar:
        lines.append(
            f"SELECT setval(pg_get_serial_sequence('{tbl}', '{col}'), COALESCE((SELECT MAX({col}) FROM {tbl}), 1), TRUE);"
        )

    lines.append("")
    lines.append("COMMIT;")
    lines.append("")

    OUT_PATH.write_text("\n".join(lines), encoding="utf-8")
    print(
        f"Üretildi: {OUT_PATH}\n"
        f"  rezervasyon={len(rez_lines)}, rezervasyon_odasi={len(rez_oda_lines)}, "
        f"rezervasyon_hizmet={len(rez_hiz_lines)}, fatura={len(fatura_lines)}, odeme={len(odeme_lines)}"
    )


if __name__ == "__main__":
    main()

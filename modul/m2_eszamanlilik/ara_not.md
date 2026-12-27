# M2 Ara Notu (K3): İşlemler ve Eşzamanlılık

**Ekip:** S7 Otel ve Pansiyon Rezervasyonu · **Yazan:** Üye 1 (berkantaydn) · **VTYS:** PostgreSQL 18.4

**Soru.** Otelde en riskli an, iki kişinin son boş odayı aynı anda istemesidir. Bu modülde eşzamanlı işlemlerin hangi hataları ürettiğini ve bunları en az maliyetle nasıl önlediğimizi ölçüyoruz.

**Yapılanlar**

1. **Üç anomali iki oturumla üretildi.** Engelleyen en düşük yalıtım düzeyi deneyle bulundu:

   | Anomali | Senaryodaki karşılığı | En düşük düzey |
   | :--- | :--- | :--- |
   | Kayıp güncelleme | İki personel aynı hizmetin fiyatını değiştirir | REPEATABLE READ |
   | Hayalet okuma | Rapor okunurken yeni rezervasyon eklenir | REPEATABLE READ |
   | Yazma çarpıklığı | Tesisin son iki personeli aynı anda pasife alınır | SERIALIZABLE |

2. **Son oda 20 istemciyle denendi.** Korumasız kodda oda 20 kişiye birden satıldı. `FOR UPDATE`, `SERIALIZABLE` + yeniden deneme ve `EXCLUDE` kısıtında oda yalnız 1 kişiye satıldı.

3. **Yük altında süre ölçüldü** (20 istemci x 10 istek, 5 koşunun medyanı): `FOR UPDATE` 234 ms, `SERIALIZABLE` 897 ms ve 355 yeniden deneme.

4. **Deadlock üretildi ve giderildi.** İki oturum iki odayı ters sırayla kilitleyince PostgreSQL 1 saniye sonra birini `40P01` hatasıyla iptal etti. Odalar hep aynı sırayla kilitlenince sorun kalmadı. Bekleyen kilitler `pg_locks` ile gözlendi.

**Şu anki karar.** Son güvence `ex_rezervasyon_odasi_cakisma` kısıtıdır; uygulama READ COMMITTED düzeyinde oda satırını `FOR UPDATE` ile kilitler (KG-12).

**Kalan iş.** K4'e kadar raporun son kontrolü ve savunma demosunun hazırlanması. Betikler ve ham sonuçlar `modul/m2_eszamanlilik/` klasöründedir.

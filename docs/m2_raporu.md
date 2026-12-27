# M2 Modül Raporu: İşlemler ve Eşzamanlılık

**Proje:** S7 Otel ve Pansiyon Rezervasyonu · **Hazırlayan:** Üye 1 (berkantaydn) · **VTYS:** PostgreSQL 18.4

## 1. Amaç ve yöntem

Bir otelde aynı anda birçok kişi rezervasyon yapar. Tek kişi çalışırken doğru olan kod, iki kişi aynı anda çalışınca yanlış sonuç verebilir. Bu raporda dört soruya cevap arıyoruz:

1. Eşzamanlı işlemler hangi hataları üretir ve bunları hangi yalıtım düzeyi engeller?
2. Son oda iki kişiye satılmadan nasıl korunur?
3. Koruma yöntemlerinin süre maliyeti nedir?
4. Kilitler birbirini beklerse (deadlock) ne olur ve nasıl önlenir?

Deneyler `modul/m2_eszamanlilik/` klasöründeki Python betikleriyle yapıldı. Betikler asıl veritabanının bir kopyasında çalışır. Her oturum ayrı bir veritabanı bağlantısıdır.

**Ölçüm ortamı.** Süreler, betiklerin yapay zekâ aracı (Claude) tarafından çalıştırıldığı 2 çekirdekli bir Linux bulut ortamında ölçüldü; istemciler ile sunucu aynı makinedeydi. Başka bir bilgisayarda milisaniyeler değişir. Yöntemler arasındaki farkın yorumu Bölüm 3'tedir.

## 2. Üç anomali

PostgreSQL'de varsayılan düzey READ COMMITTED'dır. Her anomali üç düzeyde denendi:

| Anomali | READ COMMITTED | REPEATABLE READ | SERIALIZABLE | Engelleyen en düşük düzey |
| :--- | :--- | :--- | :--- | :--- |
| Kayıp güncelleme | **Oluştu** | Engellendi | Engellendi | REPEATABLE READ |
| Hayalet okuma | **Oluştu** | Engellendi | Engellendi | REPEATABLE READ |
| Yazma çarpıklığı | **Oluştu** | **Oluştu** | Engellendi | SERIALIZABLE |

Dokuz deneyin tamamının adımları `sonuclar/anomaliler.md` dosyasındadır. Aşağıda anomalinin oluştuğu hâller gösterilmiştir.

### 2.1 Kayıp güncelleme

İki personel aynı hizmetin 300 TL'lik fiyatını okur. A 50 TL, B 100 TL zam yapmak ister. Doğru sonuç 450 TL'dir.

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `SELECT birim_fiyat …` → 300 | |
| 2 | | `SELECT birim_fiyat …` → 300 |
| 3 | `UPDATE … SET birim_fiyat = 350` | |
| 4 | `COMMIT` | |
| 5 | | `UPDATE … SET birim_fiyat = 400` |
| 6 | | `COMMIT` |

**READ COMMITTED:** Sonuç 400 TL. B, A'nın değişikliğini görmeden üzerine yazdı; A'nın zammı kayboldu ve kimse hata almadı.

**REPEATABLE READ:** 5. adımda B `40001 could not serialize access due to concurrent update` hatası aldı. PostgreSQL, B'nin gördüğü satırın o işlem başladıktan sonra değiştiğini fark eder ve işlemi durdurur. B baştan denerse 350'yi okur ve doğru sonuca ulaşır.

**Yalıtımı yükseltmeden çözüm:** Hesabı veritabanına yaptırmak yeterlidir: `UPDATE … SET birim_fiyat = birim_fiyat + 100`. Okuma ve yazma tek komutta olduğu için arada boşluk kalmaz.

### 2.2 Hayalet okuma

A bir günün girişlerini iki kez sayar. Arada B aynı güne yeni bir rezervasyon ekler.

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `SELECT count(*) … '2026-12-20'` → 0 | |
| 2 | | `INSERT INTO rezervasyon …` |
| 3 | | `INSERT INTO rezervasyon_odasi …` |
| 4 | | `COMMIT` |
| 5 | `SELECT count(*) … '2026-12-20'` → **1** | |

**READ COMMITTED:** Aynı işlem içindeki aynı sorgu iki farklı sonuç verdi, çünkü bu düzeyde her komut yeni bir anlık görüntü (snapshot) alır. Bir raporun üst toplamı ile satırları bu yüzden tutmayabilir.

**REPEATABLE READ:** İki okuma da 0 döndürdü. Bu düzeyde anlık görüntü işlemin ilk sorgusunda alınır ve sonuna kadar kullanılır. SQL standardı bu düzeyde hayalet okumaya izin verir, PostgreSQL ise daha sıkı davranır ve onu da engeller. Yani aynı adlı düzey her sistemde aynı sonucu vermez.

### 2.3 Yazma çarpıklığı

Örnek kural: her tesiste en az bir aktif personel kalmalıdır. Tesiste iki aktif personel vardır ve ikisi aynı anda pasife alınır. (Bu kural deney için seçildi, İK listemizde yoktur.)

| t | Oturum A | Oturum B |
| :-: | :--- | :--- |
| 1 | `SELECT count(*) … aktif_mi` → 2 | |
| 2 | | `SELECT count(*) … aktif_mi` → 2 |
| 3 | `UPDATE … WHERE personel_id = 1` | |
| 4 | | `UPDATE … WHERE personel_id = 2` |
| 5 | `COMMIT` | |
| 6 | | `COMMIT` |

**READ COMMITTED ve REPEATABLE READ:** İkisi de onaylandı, aktif personel sayısı 0 oldu. İki işlem de "2 kişi var, birini çıkarabilirim" diye düşündü. Farklı satırları değiştirdikleri için REPEATABLE READ bir çakışma görmedi.

**SERIALIZABLE:** B, `COMMIT` anında `40001 could not serialize access due to read/write dependencies among transactions` hatası aldı ve 1 personel kaldı. Bu düzey yalnız yazılanları değil, okunanları da izler: B'nin okuduğu sonucu A değiştirmiştir.

Yazma çarpıklığı, oda rezervasyonundaki sorunun da özüdür: iki işlem de "oda boş" diye okur ve iki ayrı satır ekler.

## 3. Son oda problemi: 20 istemci

İK-01'e göre bir oda aynı geceye iki kez satılamaz. Aşağıdaki yöntemler denendi:

| Yöntem | Nasıl çalışır |
| :--- | :--- |
| Korumasız | "Oda boş mu?" diye bak, boşsa ekle |
| Kötümser kilit | Önce oda satırını `SELECT … FOR UPDATE` ile kilitle, sonra bak ve ekle |
| SERIALIZABLE | Kilitlemeden bak ve ekle; `40001` hatasında kısa bir süre bekleyip baştan dene |
| EXCLUDE | Bakmadan ekle; çakışmayı `ex_rezervasyon_odasi_cakisma` kısıtı reddetsin |

İlk üç yöntemi tek başına görebilmek için deney kopyasında EXCLUDE kısıtı kaldırıldı. Kontrol ile kayıt arasına, uygulamanın harcadığı süreyi temsil eden 5 ms bekleme kondu. Her ölçüm 5 kez tekrarlandı, tablolarda medyan var.

### 3.1 Herkes aynı odayı isterse

20 istemci aynı odayı aynı tarihler için aynı anda ister.

| Yöntem | Alınan | Reddedilen | Çakışan çift | Yeniden deneme | Süre (ms) |
| :--- | ---: | ---: | ---: | ---: | ---: |
| Korumasız | **20** | 0 | **190** | 0 | 68 |
| FOR UPDATE | 1 | 19 | 0 | 0 | 53 |
| SERIALIZABLE | 1 | 19 | 0 | 19 | 72 |
| EXCLUDE | 1 | 19 | 0 | 0 | 71 |

Korumasız kodda aynı oda 20 kişiye satıldı. Diğer üç yöntem doğru sonucu verdi. Süreler birbirine yakın ve koşular arasında dalgalandığı için bu senaryoda "en hızlısı şudur" demiyoruz.

### 3.2 Karışık yük

20 istemcinin her biri 9 oda ve Temmuz 2026 içinden rastgele 10 istek yapar (toplam 200 istek, her yöntemde aynı istekler).

| Yöntem | Alınan | Reddedilen | Çakışan çift | Yeniden deneme | Süre (ms) | En kısa–en uzun |
| :--- | ---: | ---: | ---: | ---: | ---: | :---: |
| Korumasız | 102 | 98 | **18** | 0 | 176 | 166–183 |
| FOR UPDATE | 90 | 110 | 0 | 0 | 234 | 229–243 |
| SERIALIZABLE | 91 | 109 | 0 | **355** | 897 | 847–963 |
| EXCLUDE | 88 | 112 | 0 | 0 | 220 | 213–227 |

Alınan rezervasyon sayısı yöntemler arasında biraz değişir, çünkü hangi isteğin önce geldiği hangi sonrakilerin reddedileceğini belirler. Önemli olan, çakışan çift sayısının 0 olmasıdır.

**FOR UPDATE** yalnız aynı odayı isteyenleri sıraya sokar, farklı odalar birbirini beklemez.

**SERIALIZABLE** burada yaklaşık 4 kat yavaş kaldı. Nedeni 355 yeniden denemedir. Kontrol sorgusu bu deneyde tüm tabloyu taradığı için (`Seq Scan`) PostgreSQL, "okundu" işaretini (`SIReadLock`) tek odaya değil bütün tabloya koyar. Böylece farklı oda isteyen işlemler de birbirini iptal eder. Uygun bir indeksle bu yanlış alarmlar azalabilir; bunu ölçmedik.

### 3.3 FOR UPDATE'te sıra önemlidir

Kilit, kontrol sorgusundan **önce** alınmalıdır. READ COMMITTED'da her komut yeni anlık görüntü aldığı için, kilidi bekleyen oturum sırası gelince az önce onaylanan rezervasyonu görür ve "dolu" cevabını alır. Önce bakıp sonra kilitleseydik, eski bilgiyle karar vermiş olurduk.

## 4. Kilitlenme (deadlock)

Bir grup rezervasyonu 101 ve 102 numaralı odaları, başka bir grup aynı odaları ters sırayla kilitler:

| Süre (ms) | Oturum A | Oturum B |
| ---: | :--- | :--- |
| 9 | 101 kilitlendi | 102 kilitlendi |
| 9 | 102 isteniyor, bekliyor | 101 isteniyor, bekliyor |
| 1010 | **HATA 40P01**, ROLLBACK | 101 kilitlendi |
| 1011 | | COMMIT |

Sunucunun mesajı:

```text
ERROR:  deadlock detected
DETAIL:  Process 28573 waits for ShareLock on transaction 1559; blocked by process 28575.
Process 28575 waits for ShareLock on transaction 1558; blocked by process 28573.
CONTEXT:  while locking tuple (1,16) in relation "oda"
```

**Mesajın anlamı.** 28573 numaralı süreç, 28575'in işleminin bitmesini bekliyor; 28575 de 28573'ünkini. Bekleme bir halka oluşturduğu için ikisi de kendiliğinden bitemez. PostgreSQL, bir kilit `deadlock_timeout` (varsayılan 1 saniye) boyunca alınamayınca halka olup olmadığına bakar ve işlemlerden birini iptal eder. Hatanın 1010. ms'de gelmesi bundandır.

### 4.1 Bekleyen kilitleri görmek

Beklerken üçüncü bir bağlantıdan `pg_locks`, `pg_stat_activity` ve `pg_blocking_pids()` ile bakıldı:

| Oturum | Kilit türü | Kip | Verildi mi | Engelleyen |
| :--- | :--- | :--- | :-: | :--- |
| Oturum A | transactionid | ExclusiveLock | evet | Oturum B |
| Oturum A | transactionid | ShareLock | **hayır** | Oturum B |
| Oturum B | transactionid | ExclusiveLock | evet | Oturum A |
| Oturum B | transactionid | ShareLock | **hayır** | Oturum A |

Her işlem kendi işlem numarasını `ExclusiveLock` ile tutar. Bir satırı bekleyen oturum aslında o satırı kilitleyen işlemin bitmesini bekler ve onun numarası için `ShareLock` ister. "Verildi mi = hayır" satırları bekleyenlerdir. Engelleyen sütununda A'nın B'yi, B'nin A'yı göstermesi halkanın kendisidir.

### 4.2 Çözüm: sıralı kilitleme

İki oturum da odaları küçükten büyüğe kilitleyince deadlock oluşmadı. B, 101'i alamadığı için en baştan bekledi, elinde A'nın isteyeceği bir kilit yoktu. A bitince B devam etti. Uygulama kuralı: birden çok oda kilitlenecekse tek sorguda `ORDER BY tesis_id, oda_no FOR UPDATE` kullanılır.

## 5. Karar ve sonuç

Projede iki katmanlı koruma seçildi (KG-12):

1. **Veritabanında EXCLUDE kısıtı.** Uygulama hatalı yazılsa bile çift satış imkânsızdır. Son güvence budur.
2. **Uygulamada READ COMMITTED + `FOR UPDATE`.** Kullanıcı kısıt hatası yerine "oda dolu" cevabı alır ve yeniden deneme döngüsü gerekmez.

SERIALIZABLE'ı genel düzey yapmadık: ölçtüğümüz yükte yaklaşık 4 kat yavaştı ve her işleme yeniden deneme kodu gerektirir. Birden çok satırın birlikte sağladığı kurallarda (Bölüm 2.3) ise doğru araçtır.

Aynı yaklaşım projede ödemelerde de var: `fn_trg_odeme_toplam_kontrol` fatura satırını `FOR UPDATE` ile kilitler, böylece aynı anda gelen iki ödeme birlikte fatura toplamını aşamaz (İK-13).

**Sınırlar.** Testler tek makinede, 20 istemciyle ve kısa işlemlerle yapıldı. Ağ gecikmesi ve çok daha büyük tablolar denenmedi.

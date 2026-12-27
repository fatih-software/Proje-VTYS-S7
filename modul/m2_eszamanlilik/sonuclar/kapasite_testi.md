# M2: 20 istemcili oda testi (PostgreSQL 18.4)

Bu dosyayı `02_kapasite_testi.py` üretir. Her satır 5 koşunun medyanıdır.

## Senaryo 1: 20 istemci, son oda (oda 101, aynı tarihler)

| Yöntem | Alınan | Reddedilen | Çakışan çift | Yeniden deneme | Süre (ms, medyan) | Süre aralığı (ms) |
| :--- | ---: | ---: | ---: | ---: | ---: | :---: |
| Korumasız | 20 | 0 | 190 | 0 | 68 | 67–78 |
| FOR UPDATE | 1 | 19 | 0 | 0 | 53 | 46–59 |
| SERIALIZABLE | 1 | 19 | 0 | 19 | 72 | 36–88 |
| EXCLUDE | 1 | 19 | 0 | 0 | 71 | 66–91 |

## Senaryo 2: 20 istemci x 10 istek, 9 oda, Temmuz 2026

| Yöntem | Alınan | Reddedilen | Çakışan çift | Yeniden deneme | Süre (ms, medyan) | Süre aralığı (ms) |
| :--- | ---: | ---: | ---: | ---: | ---: | :---: |
| Korumasız | 102 | 98 | 18 | 0 | 176 | 166–183 |
| FOR UPDATE | 90 | 110 | 0 | 0 | 234 | 229–243 |
| SERIALIZABLE | 91 | 109 | 0 | 355 | 897 | 847–963 |
| EXCLUDE | 88 | 112 | 0 | 0 | 220 | 213–227 |

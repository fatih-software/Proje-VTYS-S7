# M2: Kilitlenme deneyi (PostgreSQL 18.4)

Bu dosyayı `03_kilitlenme.py` üretir.

## 1. Ters sırayla kilitleme: deadlock

| Süre (ms) | Oturum | Olay |
| ---: | :--- | :--- |
| 9 | Oturum A | oda 101 kilitlendi |
| 9 | Oturum B | oda 102 kilitlendi |
| 9 | Oturum B | oda 101 isteniyor |
| 9 | Oturum A | oda 102 isteniyor |
| 1010 | Oturum B | oda 101 kilitlendi |
| 1010 | Oturum A | HATA 40P01: deadlock detected; ROLLBACK |
| 1011 | Oturum B | COMMIT |

Sunucunun hata mesajı:

```text
ERROR:  deadlock detected
DETAIL:  Process 28573 waits for ShareLock on transaction 1559; blocked by process 28575.
Process 28575 waits for ShareLock on transaction 1558; blocked by process 28573.
HINT:  See server log for query details.
CONTEXT:  while locking tuple (1,16) in relation "oda"
```

## 2. Beklerken pg_locks görüntüsü

| Oturum | Kilit türü | Kip | Verildi mi | Beklediği | Engelleyen |
| :--- | :--- | :--- | :-: | :--- | :--- |
| Oturum A | transactionid | ExclusiveLock | evet | Lock/transactionid | Oturum B |
| Oturum A | tuple | AccessExclusiveLock | evet | Lock/transactionid | Oturum B |
| Oturum A | transactionid | ShareLock | **hayır** | Lock/transactionid | Oturum B |
| Oturum B | transactionid | ExclusiveLock | evet | Lock/transactionid | Oturum A |
| Oturum B | tuple | AccessExclusiveLock | evet | Lock/transactionid | Oturum A |
| Oturum B | transactionid | ShareLock | **hayır** | Lock/transactionid | Oturum A |

## 3. Aynı sırayla kilitleme: deadlock yok

| Süre (ms) | Oturum | Olay |
| ---: | :--- | :--- |
| 3 | Oturum A | oda 101 kilitlendi |
| 204 | Oturum A | oda 102 isteniyor |
| 204 | Oturum A | oda 102 kilitlendi |
| 205 | Oturum A | COMMIT |
| 205 | Oturum B | oda 101 kilitlendi |
| 405 | Oturum B | oda 102 isteniyor |
| 406 | Oturum B | oda 102 kilitlendi |
| 407 | Oturum B | COMMIT |

# Pemetaan Output Status Pertumbuhan Anak

Dokumen ini merangkum status pertumbuhan dan kerangka output satu hari dari `buat_menu.py` (CLI). Status dihitung oleh sistem dari data anak. Contoh JSON hanya menampilkan field penting; output sebenarnya juga berisi menu dan data lainnya.

## Ringkasan status

| Status awal           | Tanpa catatan dokter yang berlaku                            | Dengan catatan dokter yang aktif hari itu                |
| :-------------------- | :----------------------------------------------------------- | :------------------------------------------------------- |
| `plan`                | Menu dibuat                                                  | Menu dibuat dengan target dokter                         |
| `plan_with_note`      | Menu dibuat dengan catatan pertumbuhan                       | Menu dibuat dengan catatan pertumbuhan dan target dokter |
| `need_catatan_dokter` | Menu anak tidak dibuat; ID masuk `anak_perlu_catatan_dokter` | Menu dibuat; `action` output menjadi `plan_with_note`    |
| `refer_urgent`        | Menu anak tidak dibuat; ID dan pesan masuk `anak_dirujuk`    | Menu dibuat; `action` output menjadi `plan_with_note`    |

Catatan dokter dicocokkan dengan `id` anak yang wajib diisi dan unik. Nama anak tidak dipakai atau dikembalikan; output pertumbuhan memiliki `id`, dan pada respons galat peta `pertumbuhan` berkunci ID. Untuk `need_catatan_dokter` dan `refer_urgent`, menu hanya dibuat pada hari yang tercakup durasi catatan. Anak lain tetap diproses.

## 1. Semua anak mendapat menu

| Anak  | Status awal | Hasil       |
| :---- | :---------- | :---------- |
| CH001 | `plan`      | Menu dibuat |
| CH002 | `plan`      | Menu dibuat |
| CH003 | `plan`      | Menu dibuat |

```json
{
    "anak": [
        { "id": "CH001", "pertumbuhan": { "action": "plan" } },
        { "id": "CH002", "pertumbuhan": { "action": "plan" } },
        { "id": "CH003", "pertumbuhan": { "action": "plan" } }
    ],
    "catatan": {
        "anak_perlu_catatan_dokter": [],
        "anak_dirujuk": []
    }
}
```

## 2. Satu anak memiliki catatan pertumbuhan

| Anak  | Status awal      | Hasil                      |
| :---- | :--------------- | :------------------------- |
| CH001 | `plan`           | Menu dibuat                |
| CH002 | `plan_with_note` | Menu dibuat dengan catatan |
| CH003 | `plan`           | Menu dibuat                |

```json
{
    "anak": [
        { "id": "CH001", "pertumbuhan": { "action": "plan" } },
        { "id": "CH002", "pertumbuhan": { "action": "plan_with_note" } },
        { "id": "CH003", "pertumbuhan": { "action": "plan" } }
    ],
    "catatan": {
        "anak_perlu_catatan_dokter": [],
        "anak_dirujuk": []
    }
}
```

## 3. Satu anak perlu catatan dokter

| Anak  | Status awal           | Catatan dokter aktif | Hasil             |
| :---- | :-------------------- | :------------------- | :---------------- |
| CH001 | `plan`                | Tidak ada            | Menu dibuat       |
| CH002 | `need_catatan_dokter` | Tidak ada            | Menu tidak dibuat |
| CH003 | `plan`                | Tidak ada            | Menu dibuat       |

```json
{
    "anak": [
        { "id": "CH001", "pertumbuhan": { "action": "plan" } },
        { "id": "CH003", "pertumbuhan": { "action": "plan" } }
    ],
    "catatan": {
        "anak_perlu_catatan_dokter": ["CH002"],
        "anak_dirujuk": []
    }
}
```

## 4. Satu anak perlu rujukan segera

| Anak  | Status awal    | Catatan dokter aktif | Hasil                      |
| :---- | :------------- | :------------------- | :------------------------- |
| CH001 | `plan`         | Tidak ada            | Menu dibuat                |
| CH002 | `refer_urgent` | Tidak ada            | Menu tidak dibuat; dirujuk |
| CH003 | `plan`         | Tidak ada            | Menu dibuat                |

```json
{
    "anak": [
        { "id": "CH001", "pertumbuhan": { "action": "plan" } },
        { "id": "CH003", "pertumbuhan": { "action": "plan" } }
    ],
    "catatan": {
        "anak_perlu_catatan_dokter": [],
        "anak_dirujuk": [{ "id": "CH002", "pesan": ["Pesan rujukan dari sistem"] }]
    }
}
```

Isi `pesan` di atas adalah contoh singkat; pesan sebenarnya mengikuti hasil penilaian sistem.

## 5. Catatan dokter aktif untuk anak yang sebelumnya terhalang

| Anak  | Status awal                               | Catatan dokter aktif | Hasil                                |
| :---- | :---------------------------------------- | :------------------- | :----------------------------------- |
| CH001 | `plan`                                    | Tidak ada            | Menu dibuat                          |
| CH002 | `need_catatan_dokter` atau `refer_urgent` | Ada                  | Menu dibuat mengikuti catatan dokter |
| CH003 | `plan`                                    | Tidak ada            | Menu dibuat                          |

```json
{
    "anak": [
        { "id": "CH001", "pertumbuhan": { "action": "plan" } },
        { "id": "CH002", "pertumbuhan": { "action": "plan_with_note" } },
        { "id": "CH003", "pertumbuhan": { "action": "plan" } }
    ],
    "catatan": {
        "anak_perlu_catatan_dokter": [],
        "anak_dirujuk": []
    }
}
```

Di luar durasi catatan, CH002 tidak mendapat menu dan tercatat pada daftar sesuai status awalnya. **Jumlah elemen `hari[].anak` tidak dijamin sama antarhari**: anak yang memiliki catatan dokter aktif hanya muncul pada hari yang tercakup durasi catatan, sedangkan pada hari di luar durasi anak tersebut tidak mendapat menu dan masuk ke daftar `catatan` sesuai status awalnya. Jika durasi catatan hanya mencakup sebagian hari, isi `anak` dan `catatan` memang dapat berbeda antarhari. Anak yang terblokir permanen sejak gerbang awal tetap tidak muncul pada hari 1 sampai 7.

## 6. Semua anak terhalang

### 6.1. Output CLI

| Kondisi                                                       | Output CLI                                                                                    |
| :------------------------------------------------------------ | :-------------------------------------------------------------------------------------------- |
| Semua anak perlu rujukan dan tidak punya catatan yang dipakai | `meals_1.json` berisi `error`, `pertumbuhan`, dan `anak_dirujuk`                              |
| Semua anak yang tersisa perlu catatan dokter                  | `meals_1.json` berisi `error`, `pertumbuhan`, `anak_perlu_catatan_dokter`, dan `anak_dirujuk` |

Tabel di atas hanya berlaku untuk alur CLI `buat_menu.py`. Perubahan status HTTP berlaku pada endpoint API; CLI masih menggunakan format `error` lama. Periksa `error` di `meals_1.json`: exit code dapat tetap 0. Berkas hari lain dari proses sebelumnya dapat tertinggal.

### 6.2. Output API terbaru

Pada `POST /api/v1/menu/generate`, seluruh anak terhalang adalah hasil klinis yang valid, bukan kegagalan sistem. Endpoint mengembalikan HTTP **200** tanpa `hari`, dengan `meta` root, `anak: []`, `catatan`, dan `pertumbuhan`. `meta` root mempertahankan konteks rencana tujuh hari (`total_hari`, `jumlah_anak`, `tanggal_mulai`), tetapi bukan `meta` per-hari karena tidak ada menu harian.

#### Contoh: semua anak perlu rujukan urgent

```json
{
    "meta": {
        "total_hari": 7,
        "jumlah_anak": 1,
        "tanggal_mulai": "2026-10-29"
    },
    "anak": [],
    "catatan": {
        "anak_perlu_catatan_dokter": [],
        "anak_dirujuk": [
            {
                "id": "CH001",
                "pesan": ["Rujuk CH001 ke dokter/fasilitas kesehatan."]
            }
        ]
    },
    "pertumbuhan": {
        "CH001": {
            "id": "CH001",
            "action": "refer_urgent",
            "status": { "wfl": "severe_wasting" },
            "pesan": ["Rujuk CH001 ke dokter/fasilitas kesehatan."]
        }
    }
}
```

#### Contoh: semua anak perlu catatan dokter

```json
{
    "meta": {
        "total_hari": 7,
        "jumlah_anak": 1,
        "tanggal_mulai": "2026-10-29"
    },
    "anak": [],
    "catatan": {
        "anak_perlu_catatan_dokter": ["CH002"],
        "anak_dirujuk": []
    },
    "pertumbuhan": {
        "CH002": {
            "id": "CH002",
            "action": "need_catatan_dokter",
            "status": { "wfa": "underweight" },
            "pesan": ["CH002 memerlukan catatan dokter sebelum menu dibuat."]
        }
    }
}
```

Aplikasi pemanggil cukup memeriksa `anak` dan `catatan`. Jika `anak` kosong, daftar pada `catatan.anak_perlu_catatan_dokter` atau `catatan.anak_dirujuk` menjelaskan alasan seluruh anak tidak mendapat menu; `hari` tidak ada karena menu memang tidak dibuat.

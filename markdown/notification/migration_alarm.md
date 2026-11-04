# Implementation Plan: Migrasi Data Alarm ke Database

## Latar Belakang

Saat ini, data 5 alarm makan (Sarapan, Selingan Siang, Makan Siang, Selingan Sore, Makan Malam) disimpan sebagai konstanta hardcoded di `alarm_dummy_data.dart` dan di-persist secara lokal menggunakan `HydratedBloc`.

**Masalah:**
- Data tidak konsisten antar perangkat / reinstall.
- Waktu alarm (jam) tidak bisa dikontrol dari server.
- Status `isOn` tidak bisa digunakan sebagai dasar push notification dari server.

**Tujuan:** Pindahkan definisi alarm beserta status on/off-nya ke database sehingga server bisa membaca siapa yang perlu di-notifikasi pada waktu tertentu.

---

## Rancangan Database

Gunakan **dua tabel** untuk memisahkan definisi template alarm (global) dan preferensi per-user.

### Tabel 1: `meal_reminder_templates` (Data Master / Seed)

Berisi 5 alarm default global — waktu bersifat **eksplisit** sesuai data dummy yang ada, dan tidak boleh diubah oleh user.

```sql
CREATE TABLE meal_reminder_templates (
    id          SERIAL PRIMARY KEY,
    meal_time   meal_time_type NOT NULL UNIQUE,  -- pakai ENUM yg sudah ada
    title       VARCHAR(100) NOT NULL,            -- "Sarapan", "Makan Siang", dst.
    start_hour  SMALLINT NOT NULL,                -- 0-23
    start_min   SMALLINT NOT NULL DEFAULT 0,
    end_hour    SMALLINT NOT NULL,
    end_min     SMALLINT NOT NULL DEFAULT 0
);
```

**Seed Data (INSERT sekali saat migration):**

| `meal_time`       | `title`         | `start` | [end](file:///f:/Project/ProjectLomba/nusagizi/lib/core/di/service_locator.dart#187-803)    |
| :---------------- | :-------------- | :------ | :------- |
| `breakfast`       | Sarapan         | 07:00   | 08:00    |
| `morning_snack`   | Selingan Siang  | 10:00   | 11:00    |
| `lunch`           | Makan Siang     | 12:00   | 13:00    |
| `afternoon_snack` | Selingan Sore   | 15:00   | 16:00    |
| `dinner`          | Makan Malam     | 18:00   | 19:00    |

> Tabel ini adalah master read-only. Data ditambah via SQL migration, bukan lewat API.

---

### Tabel 2: `mother_meal_alarms` (Preferensi Per-User)

Menyimpan status `is_active` untuk setiap alarm milik setiap ibu.

```sql
CREATE TABLE mother_meal_alarms (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    mother_id       UUID NOT NULL REFERENCES mother_profiles(id) ON DELETE CASCADE,
    template_id     INT  NOT NULL REFERENCES meal_reminder_templates(id) ON DELETE CASCADE,
    is_active       BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),

    UNIQUE (mother_id, template_id)   -- 1 ibu hanya punya 1 state per template
);

CREATE INDEX idx_mother_meal_alarms_mother_id ON mother_meal_alarms(mother_id);
CREATE TRIGGER trg_mother_meal_alarms_updated_at BEFORE UPDATE ON mother_meal_alarms
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();
```

**Kapan baris ini di-create?**
- Saat ibu selesai onboarding → server otomatis INSERT 5 baris (1 per template, `is_active = false`) untuk `mother_id` yang baru, atau dibuat **lazy** saat pertama kali endpoint GET alarm dipanggil (jika belum ada, server seed-kan dulu baru return).

---

## Relasi Antar Tabel

```mermaid
erDiagram
    mother_profiles ||--o{ mother_meal_alarms : "has"
    meal_reminder_templates ||--o{ mother_meal_alarms : "defines"

    meal_reminder_templates {
        int id PK
        meal_time_type meal_time
        varchar title
        smallint start_hour
        smallint start_min
        smallint end_hour
        smallint end_min
    }

    mother_meal_alarms {
        uuid id PK
        uuid mother_id FK
        int template_id FK
        boolean is_active
        timestamptz updated_at
    }
```

---

## API Endpoints (Backend Go)

| Method   | Path                        | Deskripsi                                      |
| :------- | :-------------------------- | :--------------------------------------------- |
| `GET`    | `/profile/alarms`           | Ambil 5 alarm ibu (join template + user state). Lazy-seed jika belum ada. |
| `PATCH`  | `/profile/alarms/:template_id` | Toggle `is_active` untuk satu alarm.        |

**Response GET:**
```json
[
  {
    "id": "uuid-...",
    "template_id": 1,
    "meal_time": "breakfast",
    "title": "Sarapan",
    "start_hour": 7,
    "start_min": 0,
    "end_hour": 8,
    "end_min": 0,
    "is_active": false
  }
]
```

---

## Perubahan Flutter

```mermaid
flowchart LR
    subgraph Sebelum["Sebelum"]
        D1["alarm_dummy_data.dart\n(Hardcoded)"] --> AC1["AlarmCubit\n(HydratedBloc)"]
    end

    subgraph Sesudah["Sesudah"]
        API["Backend API\n/profile/alarms"] --> DS["AlarmRemoteDataSource"]
        DS --> AR["AlarmRepository"]
        AR --> AC2["AlarmCubit\n(Cubit biasa)"]
    end
```

1. **[DELETE]** [lib/core/constants/alarm_dummy_data.dart](file:///f:/Project/ProjectLomba/nusagizi/lib/core/constants/alarm_dummy_data.dart)
2. **[MODIFY]** [AlarmEntity](file:///f:/Project/ProjectLomba/nusagizi/lib/features/mother/profile/domain/entities/alarm_entity.dart#3-21) / [AlarmModel](file:///f:/Project/ProjectLomba/nusagizi/lib/features/mother/profile/data/models/alarm_model.dart#3-48) → tambah field `templateId`, `startHour`, `startMin`, `endHour`, `endMin`; hapus `hour` & `minute` yang ambigu.
3. **[NEW]** `AlarmRemoteDataSource` → panggil `GET /profile/alarms` dan `PATCH /profile/alarms/:id`
4. **[NEW]** `AlarmRepository` + `GetAlarmsUseCase` + `ToggleAlarmUseCase`
5. **[MODIFY]** [AlarmCubit](file:///f:/Project/ProjectLomba/nusagizi/lib/features/mother/profile/presentation/cubit/alarm_cubit.dart#6-52) → ganti `HydratedCubit` menjadi [Cubit](file:///f:/Project/ProjectLomba/nusagizi/lib/features/mother/profile/presentation/cubit/alarm_cubit.dart#6-52) biasa; [initializeIfEmpty()](file:///f:/Project/ProjectLomba/nusagizi/lib/features/mother/profile/presentation/cubit/alarm_cubit.dart#9-29) diganti `fetchAlarms()`
6. **[MODIFY]** [service_locator.dart](file:///f:/Project/ProjectLomba/nusagizi/lib/core/di/service_locator.dart) → daftarkan datasource, repo, dan usecase baru

---

## Verification Plan

1. **Database**: Jalankan migration dan verifikasi 5 baris seed di `meal_reminder_templates`.
2. **API**: Panggil `GET /profile/alarms` untuk user baru → pastikan server lazy-seed 5 baris dan return data yang benar.
3. **Flutter**: Buka halaman alarm → list tampil dari API, bukan dari konstanta lokal.
4. **Toggle**: Tap toggle alarm → `PATCH` dipanggil → status berubah dan persisten setelah restart app.

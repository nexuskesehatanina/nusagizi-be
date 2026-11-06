# Konsep: Server-Side Cron Job untuk Generate Menu Mingguan

## Masalah Saat Ini

Saat ini Flutter yang memegang tanggung jawab mencatat kapan menu terakhir di-generate ([MidnightSyncCubit](file:///f:/Project/ProjectLomba/nusagizi/lib/features/mother/nutrition/presentation/cubit/midnight_sync_cubit.dart#4-33)). Ini bermasalah karena:

- Hanya berjalan saat app dibuka
- Timer tengah malam tidak reliable jika app tertutup
- State tersimpan di device, tidak sinkron antar HP

---

## Tujuan

> Pindahkan tanggung jawab "kapan harus generate menu" dari Flutter ke Server.

---

## Alur Baru: Big Picture

```mermaid
flowchart TD
    A[🕛 Setiap hari jam 00:00 WIB\nServer Cron Job berjalan] --> B

    B[Ambil semua mother_profiles\ndari database] --> C

    C{Untuk setiap profil:\nlast_menu_generate_date\n>= 7 hari lalu\natau NULL?}

    C -- Tidak --> D[⏩ Skip, lanjut ke profil berikutnya]
    C -- Ya --> E[🤖 Panggil AI Food Engine\nuntuk generate menu]

    E --> F{Berhasil?}
    F -- Ya --> G[✅ Simpan menu ke database\nUpdate last_menu_generate_date = hari ini]
    F -- Tidak --> H[❌ Log error, coba lagi besok]

    G --> I[🔔 Kirim Push Notif via OneSignal:\nMenu minggu ini sudah siap!]
    I --> J[Lanjut ke profil berikutnya]
    D --> J
    H --> J
```

---

## Alur Flutter Setelah Migrasi

Karena cron sudah jalan jam 00:00, saat user membuka app **menu sudah pasti tersedia**.
Flutter cukup fetch dan tampilkan — tidak perlu logika apapun soal kapan generate.

```mermaid
flowchart TD
    A[User buka halaman Nutrisi] --> B[Fetch menu dari server]
    B --> C[✅ Tampilkan menu normal]
```

### Edge Case: Cron Gagal

Ketika cron gagal, menu bisa kosong saat user buka app. Solusinya adalah **lazy generation** — server tidak hanya mengembalikan data, tapi juga memastikan menu ada saat dipanggil. Lihat seksi **Rancangan: Fallback Lazy Generation** di bawah.

> [!NOTE]
> Flutter **tidak perlu tahu** soal siklus 7 hari. Layar loading sudah ada ([\_buildGeneratingMenuScreen](file:///f:/Project/ProjectLomba/nusagizi/lib/features/mother/nutrition/presentation/pages/nutrition_page.dart#422-466)) dan cukup ditampilkan saat response menu kosong — apapun alasannya.

---

## Rancangan: Fallback Lazy Generation

Cron adalah jalur utama, namun tidak 100% dijamin berhasil. Untuk memastikan user **selalu mendapatkan menu setiap 7 hari**, endpoint `GET /nutrition/today` ikut bertanggung jawab sebagai fallback.

### Alur Server (dalam endpoint `GET /nutrition/today`)

```mermaid
flowchart TD
    A["Flutter: GET /nutrition/today"] --> B{Menu hari ini\nsudah ada?}
    B -- Ya --> C[Return menu langsung]
    B -- Tidak --> D{"last_menu_generate_date\n>= 7 hari atau NULL?"}
    D -- Tidak --> E[Return kosong\nbukan waktunya generate]
    D -- Ya --> F[Trigger generate menu\ndi background]
    F --> G["Return status: generating"]
    G --> H[Flutter tampilkan\nlayar loading]
    H --> I[User dapat menu\nsaat refresh berikutnya]
```

### Aturan Penting: Kapan `last_menu_generate_date` Diupdate

> [!IMPORTANT]
> `last_menu_generate_date` **hanya diupdate setelah generate berhasil**, bukan saat generate dimulai. Jika generate gagal di tengah jalan, siklus berikutnya (cron atau buka app) akan mencoba lagi karena tanggal belum bergeser.

```mermaid
flowchart LR
    A[Generate dimulai] --> B{Berhasil?}
    B -- Ya --> C["Update last_menu_generate_date = hari ini"]
    B -- Tidak --> D["Tidak update tanggal\nBesok cron atau lazy gen coba lagi"]
```

### Dua Lapisan Jaminan

| Layer                          | Trigger         | Kapan Jalan                           | Keterangan                          |
| ------------------------------ | --------------- | ------------------------------------- | ----------------------------------- |
| **Cron** (primary)             | Otomatis server | Setiap hari jam 00:00 WIB             | Ideal, tanpa user perlu membuka app |
| **Lazy Generation** (fallback) | User buka app   | Saat `GET /nutrition/today` dipanggil | Jaring pengaman jika cron gagal     |

### Alur Flutter: Tidak Ada Perubahan Logika

Flutter tidak perlu mengetahui apakah menu berasal dari cron atau lazy generation. Alurnya tetap sama:

```mermaid
flowchart TD
    A[Buka halaman Nutrisi] --> B["GET /nutrition/today"]
    B --> C{Response?}
    C -- Menu tersedia --> D[Tampilkan menu]
    C -- "Status: generating" --> E["Tampilkan layar loading\nRefresh setelah beberapa saat"]
    C -- Error --> F["Pesan error + Tombol Coba Lagi"]
```

---

## Rancangan: Generate Menu Setelah Profil Anak Dibuat

Menu awal ditrigger setelah profil anak berhasil dibuat melalui endpoint `POST /children`—bukan saat onboarding umum atau saat `mother_profile` dibuat. Handler membuat profil anak terlebih dahulu, lalu memanggil `MenuService.GenerateFromChild` secara sinkron.

```mermaid
flowchart TD
    A[Ibu mengirim POST /children] --> B[Backend menyimpan profil anak]
    B -->|berhasil| C[Backend memanggil GenerateFromChild secara sinkron]
    C --> D{Generate dan simpan menu berhasil?}
    D -->|Ya| E[Update last_menu_generate_date]
    E --> F[Handler mengembalikan 201 Created]
    D -->|Tidak| G[Catat error generate]
    G --> H[Profil anak tetap tersimpan dan handler mengembalikan 201]
    F --> I[Aplikasi mengambil data nutrisi/menu]
    H --> I
```

`GenerateFromChild` menyusun menu untuk **seluruh anak milik ibu**, bukan hanya anak yang baru dibuat. Pemanggilan terjadi setiap kali profil anak dibuat; bila profil ibu sudah memiliki menu yang baru dibuat kurang dari 7 hari lalu, alur `POST /children` saat ini tetap memanggil generate langsung—pemeriksaan interval 7 hari hanya ada pada cron dan lazy trigger.

`last_menu_generate_date` diperbarui setelah menu berhasil disimpan. Jika generate atau penyimpanan gagal, error dicatat, tetapi profil anak tidak dibatalkan dan endpoint tetap merespons `201 Created`. Karena itu, respons `201` menjamin profil anak berhasil dibuat, **bukan** bahwa menu sudah tersedia.

**Contoh siklus:**

| Tanggal              | Event                     | Keterangan                                              |
| -------------------- | ------------------------- | ------------------------------------------------------- |
| 11 Oct               | `POST /children` berhasil | Backend langsung mencoba generate menu seluruh anak ibu |
| 11 Oct               | Generate berhasil         | Menu disimpan dan `last_menu_generate_date` diperbarui  |
| 12 Oct jam 00:00 WIB | Cron berjalan             | Belum 7 hari sejak tanggal generate → skip              |
| 18 Oct jam 00:00 WIB | Cron berjalan             | Sudah ≥7 hari → cron mencoba generate menu baru 🔄      |

---

## Dimana `last_menu_generate_date` Disimpan?

Di tabel `mother_profiles` di database server:

```
mother_profiles
├── id
├── user_id
├── last_menu_generate_date  ← kolom baru (DATE, nullable)
├── created_at
└── updated_at
```

Kolom ini `NULL` untuk user baru, dan diisi setiap kali menu berhasil di-generate.

---

## Perbandingan Sebelum vs Sesudah

| Aspek                      | Sekarang (Flutter)        | Sesudah (Server Cron)       |
| -------------------------- | ------------------------- | --------------------------- |
| **Siapa yang trigger**     | Flutter (client)          | Server                      |
| **Bekerja saat app tutup** | ❌ Tidak                  | ✅ Ya                       |
| **Konsisten antar device** | ❌ Hanya di HP yang aktif | ✅ Selalu sinkron           |
| **Waktu generate**         | Bergantung user buka app  | Setiap hari jam 00:00 WIB   |
| **Notifikasi**             | Tidak ada                 | ✅ Push notif via OneSignal |
| **Kompleksitas Flutter**   | Tinggi                    | Sangat rendah               |

---

## Yang Dihapus dari Flutter

- [MidnightSyncCubit](file:///f:/Project/ProjectLomba/nusagizi/lib/features/mother/nutrition/presentation/cubit/midnight_sync_cubit.dart#4-33) ← dihapus total
- Timer tengah malam ← dihapus
- `AppLifecycleListener` untuk cek generate ← dihapus
- Logika [\_checkAndGenerate()](file:///f:/Project/ProjectLomba/nusagizi/lib/features/mother/nutrition/presentation/pages/nutrition_page.dart#86-92) ← dihapus

---

## Ringkasan Komponen yang Berubah

```mermaid
flowchart LR
    subgraph Dihapus["🗑️ Dihapus dari Flutter"]
        A[MidnightSyncCubit]
        B[MidnightSyncEntity]
        C[Timer midnight]
        D[AppLifecycleListener sync]
    end

    subgraph Tambah["➕ Ditambah di Backend"]
        E[Kolom last_menu_generate_date\ndi mother_profiles]
        F[Cron Job\ntiap 00:00 WIB]
        G[Logic: cek 7 hari\nper mother_profile]
    end

    subgraph Tetap["✅ Tidak Berubah di Flutter"]
        H[fetchNutritionToday]
        I[Layar loading\nsaat menu kosong]
        J[Tombol Generate Manual]
    end
```

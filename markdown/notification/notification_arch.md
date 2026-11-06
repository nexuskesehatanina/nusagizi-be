# Arsitektur Sistem Nusagizi

Sistem Nusagizi terdiri dari tiga komponen utama yang bekerja bersama:

- **Flutter** — Aplikasi mobile cross-platform (Android/iOS)
- **Go Backend** — REST API server yang berjalan di Railway
- **OneSignal** — Platform push notification pihak ketiga

---

## 1. Gambaran Besar (High-Level Overview)

```mermaid
flowchart TD
    Flutter["📱 Flutter App\n(Android / iOS)"]
    GoAPI["⚙️ Go Backend\n(Railway)"]
    DB[("🗄️ PostgreSQL\n(Railway)")]
    AI["🤖 AI Food Engine\n(External HTTP)"]
    OS["🔔 OneSignal\nNotification Platform"]
    R2["☁️ Cloudflare R2\n(Object Storage)"]

    Flutter -- "REST API (HTTPS)" --> GoAPI
    GoAPI -- "SQL queries" --> DB
    GoAPI -- "HTTP POST (menu gen)" --> AI
    GoAPI -- "Upload / pre-signed URL" --> R2
    GoAPI -- "Create Notification (SDK)" --> OS
    OS -- "FCM / APNs push" --> Flutter
```

---

## 2. Arsitektur Go Backend

Backend mengikuti pola **layered architecture** berlapis:

```
cmd/api/
  └── main.go           ← Entry point: DI, wiring, server startup

internal/
  ├── config/           ← Env vars loading (DB, Auth0, OneSignal, etc.)
  ├── repository/       ← Query SQL ke PostgreSQL
  ├── services/         ← Business logic / orchestration
  ├── handlers/         ← HTTP handlers (Gin)
  ├── pusher/           ← Satu-satunya titik integrasi dengan OneSignal SDK
  ├── scheduler/        ← Cron job runner (robfig/cron)
  └── models/           ← Shared domain models
```

### Aturan Dependensi (Dependency Rules)

```mermaid
flowchart LR
    H["handlers"] --> S["services"]
    S --> R["repository"]
    S --> P["pusher (SendFunc)"]
    Sched["scheduler"] --> S
    R --> DB[("PostgreSQL")]
    P --> OS["OneSignal SDK"]
```

> **Pusher** adalah satu-satunya layer yang berinteraksi langsung dengan SDK OneSignal.
> **Services** hanya mengenal abstraksi `SendFunc`, bukan SDK.

---

## 3. Alur Push Notification

### 3a. Cron Job — Notifikasi Mingguan

Setiap hari pukul **00:00 WIB**, cron job memeriksa semua profil ibu:

```mermaid
sequenceDiagram
    participant Cron as Scheduler (00:00 WIB)
    participant CronSvc as CronMenuService
    participant DB as PostgreSQL
    participant AI as AI Food Engine
    participant NotifSvc as NotificationService
    participant Pusher as pusher.NewSender
    participant OS as OneSignal

    Cron->>CronSvc: RunDailyMenuCron()
    CronSvc->>DB: GetAllForMenuCron()
    DB-->>CronSvc: [] MotherProfileForMenuCron

    loop Setiap profil ibu
        CronSvc->>CronSvc: last_menu_generate_date NULL atau >= 7 hari?
        alt Eligible
            CronSvc->>AI: GenerateMenu(userID)
            AI-->>CronSvc: menu data
            CronSvc->>DB: simpan menu + update last_menu_generate_date
            CronSvc-->>NotifSvc: NotifyWeeklyMenuGenerated (goroutine)
            NotifSvc->>Pusher: SendFunc(motherUserID, Notif)
            NotifSvc->>DB: GetCaregiverUserIDs
            NotifSvc->>Pusher: SendFunc(caregiverIDs, Notif)
            Pusher->>OS: CreateNotificationWithRetry
            OS-->>Flutter: Push via FCM / APNs
        else Belum 7 hari
            CronSvc->>CronSvc: skip
        end
    end
```

### 3b. Request-Triggered — Self-Healing / Onboarding

Saat Flutter menambah anak pertama atau membuka halaman tertentu, backend mengecek apakah menu perlu digenerate:

```mermaid
sequenceDiagram
    participant F as Flutter App
    participant H as Handler (HTTP)
    participant CronSvc as CronMenuService
    participant AI as AI Food Engine
    participant NotifSvc as NotificationService
    participant OS as OneSignal

    F->>H: POST /children (tambah anak)
    H->>CronSvc: TriggerIfNeeded(userID)
    CronSvc->>DB: GetLastMenuGenerateDate(userID)
    alt NULL atau >= 7 hari
        CronSvc-->>H: triggered = true
        H-->>F: 201 Created (tidak menunggu generate)
        Note over CronSvc: goroutine berjalan di background
        CronSvc->>AI: GenerateMenu()
        CronSvc->>NotifSvc: NotifyWeeklyMenuGenerated()
        NotifSvc->>OS: CreateNotificationWithRetry
        OS-->>F: Push "Menu minggu ini sudah siap!"
    else Belum 7 hari
        CronSvc-->>H: triggered = false
        H-->>F: 201 Created (tanpa generate)
    end
```

### 3c. Reminder Notifications (Cron Harian)

Selain menu, ada tiga cron reminder lain yang juga mengirim push:

| Cron Job           | Jadwal                        | Trigger Kondisi                      |
| ------------------ | ----------------------------- | ------------------------------------ |
| `remind_no_photo`  | 20:00 WIB setiap hari         | Tidak ada foto makan hari ini        |
| `remind_no_growth` | 09:00 WIB tgl 25 setiap bulan | Belum input tumbuh kembang bulan ini |
| `remind_no_kpsp`   | 09:00 WIB setiap Senin        | Anak sudah waktunya screening KPSP   |

---

## 4. Alur End-to-End Notifikasi (Full Flow)

Bagian ini menjelaskan **perjalanan lengkap sebuah notifikasi**, mulai dari backend memutuskan untuk mengirim, hingga notifikasi muncul di layar pengguna dan Flutter menanganinya.

```mermaid
sequenceDiagram
    participant BE as Go Backend
    participant Pusher as pusher (onesignal.go)
    participant SDK as OneSignal Go SDK
    participant OSCloud as OneSignal Cloud
    participant FCM as FCM / APNs
    participant OS_Flutter as OneSignal Flutter SDK
    participant App as Flutter App

    Note over BE,Pusher: ① Backend memutuskan kirim notifikasi
    BE->>Pusher: SendFunc(userIDs, Notif{Type, Title, Body, Extra})

    Note over Pusher: ② Bagi userIDs per batch (maks.2000)
    Pusher->>Pusher: buildNotification()\n• app_id\n• target_channel: push\n• include_aliases.external_id\n• headings (en+id)\n• contents (en+id)\n• data: {type, ...extra}

    Note over Pusher,SDK: ③ Kirim ke OneSignal via SDK
    Pusher->>SDK: CreateNotificationWithRetry(restAuth, notification, nil)
    SDK->>SDK: Auto-generate idempotency_key (UUID)
    SDK->>OSCloud: POST /notifications\nAuthorization: Key <REST_API_KEY>

    alt HTTP 429 atau 503
        OSCloud-->>SDK: 429 Too Many Requests\n(Retry-After: 30)
        SDK->>SDK: wait 30s → retry dengan key yang SAMA
        SDK->>OSCloud: POST /notifications (retry)
    end

    Note over OSCloud: ④ OneSignal mencari subscription
    OSCloud->>OSCloud: Lookup subscriptions\nwhere external_id IN (userIDs)\nAND channel = push\nAND opted_in = true

    alt Ada subscriber aktif
        OSCloud-->>SDK: 200 OK {id: "notif-uuid"}
        SDK-->>Pusher: result.Response.Id != ""
        Pusher-->>BE: nil (sukses)

        Note over OSCloud,FCM: ⑤ OneSignal mendistribusikan ke delivery provider
        OSCloud->>FCM: Kirim ke token FCM (Android)
        OSCloud->>FCM: Kirim ke token APNs (iOS)
        FCM->>OS_Flutter: Payload push notification tiba di device

        Note over OS_Flutter,App: ⑥ Flutter menerima dan menampilkan notifikasi
        OS_Flutter->>App: onNotificationWillDisplay()\natau onNotificationOpened()
        App->>App: Tampilkan notifikasi di system tray
        App->>App: (Opsional) routing ke halaman terkait\nbased on data["type"]

    else Tidak ada subscriber (semua opt-out)
        OSCloud-->>SDK: 200 OK {id: ""}
        SDK-->>Pusher: IsMessageNotSent = true
        Pusher-->>BE: error "notification not sent"
    end
```

### Penjelasan Komprehensif Tiap Tahap (Deep-Dive Description)

Berikut adalah rincian mendalam mengenai apa yang terjadi di balik layar pada setiap tahap pemrosesan notifikasi:

#### Tahap 1: Evaluasi & Pemicu di Backend (Domain & Service Layer)

- **Sumber Pemicu (Trigger Source)**: Pemicu notifikasi terbagi menjadi dua kategori utama:
    1. _Scheduled Cron_: Dijalankan otomatis oleh engine cron internal (`internal/scheduler/scheduler.go`) berdasarkan jadwal WIB (misalnya pembuatan menu pukul 00:00 WIB, atau reminder foto makan malam pukul 20:00 WIB).
    2. _Event-Driven / Onboarding_: Dipicu ketika ada aksi dari pengguna melalui REST API, misalnya saat seorang ibu pertama kali menambahkan data anak (`POST /children`), backend secara proaktif memicu pembuatan menu awal dan pengiriman notifikasinya.
- **Query Database**: Service (`NotificationService` atau `CronMenuService`) menghubungi repository untuk melakukan query ke database PostgreSQL (`repository.NotificationRepository` & `repository.MotherProfileRepository`). Query ini menyaring secara spesifik user-user yang berhak mendapatkan notifikasi (misal: user yang belum input foto hari ini, atau orang tua yang anaknya jatuh tempo pemeriksaan KPSP).
- **Pengemasan Domain Model**: Data hasil query dipetakan ke dalam model domain internal `models.Notif` yang berisi:
    - `Type`: Identifier event (misalnya `WEEKLY_MENU_GENERATED`, `NO_PHOTO_DAILY`, `NO_GROWTH_MONTHLY`, `NO_KPSP`).
    - `Title`: Judul pesan notifikasi berbahasa Indonesia.
    - `Body`: Teks isi notifikasi informatif.
    - `Extra`: Pasangan key-value data tambahan untuk keperluan context (misal `child_id`, tanggal, URL target).
      _Catatan Arsitektur_: Domain service sama sekali tidak mengenal SDK OneSignal. Service hanya memanggil kontrak abstraksi `SendFunc(ctx, userIDs, notif)`.
- **Eksekusi Asinkron (Non-Blocking)**: Khusus pada event pembuatan menu, pemanggilan notifikasi dibungkus dalam goroutine terpisah (`go func()`) dengan context timeout khusus (30 detik). Hal ini menjamin bahwa respon HTTP ke klien Flutter atau iterasi cron job berikutnya tidak akan terblokir oleh latency jaringan push notification.

#### Tahap 2: Serialisasi & Penyiapan Batch di Pusher (`internal/pusher/onesignal.go`)

- **Penyerahan ke Pusher**: Closure `SendFunc` menerima daftar string UUID pengguna (`userIDs`) dan objek `models.Notif`.
- **Batch Chunking**: Batas aman OneSignal untuk alias per request adalah 2.000 user. Pusher melakukan pemecahan slice secara dinamis:
    ```go
    for i := 0; i < len(userIDs); i += batchSize {
        batch := userIDs[i:min(i+batchSize, len(userIDs))]
        ...
    }
    ```
    Jika ada 4.500 user, pusher akan memecahnya secara transparan menjadi 3 request batch (2.000, 2.000, dan 500).
- **Konstruksi Typed Payload SDK**: Untuk setiap batch, pusher membentuk `onesignal.Notification`:
    1. `SetTargetChannel("push")`: Menginstruksikan OneSignal bahwa jalur pengiriman adalah mobile push notification.
    2. `SetIncludeAliases(map[string][]string{"external_id": externalIDs})`: Menargetkan perangkat pengguna berdasarkan alias `external_id` (yaitu UUID user di PostgreSQL).
    3. `SetHeadings` & `SetContents`: Diisi menggunakan `onesignal.LanguageStringMap` dengan bahasa Inggris (`SetEn`) dan bahasa Indonesia (`SetId`) agar teks notifikasi tampil konsisten di semua konfigurasi locale perangkat.
    4. `SetData`: Payload map dictionary disematkan ke field data push notification agar aplikasi Flutter dapat membaca `type` event dan data custom lainnya saat payload diterima.

#### Tahap 3: Pengiriman Melalui OneSignal Go SDK & Mekanisme Ketahanan Jaringan

- **Autentikasi Aman**: Kredensial OneSignal REST API Key diinjeksikan ke dalam konteks HTTP request melalui `context.WithValue(ctx, onesignal.RestApiKey, apiKey)`.
- **Idempotent Retry Otomatis (`CreateNotificationWithRetry`)**: Pusher mengeksekusi method `apiClient.DefaultApi.CreateNotificationWithRetry`. Di dalam SDK:
    - Sebuah **Idempotency Key (UUIDv4)** di-generate secara otomatis dan disematkan pada request header.
    - Jika terjadi kendala jaringan sementara, atau server OneSignal merespon dengan status `HTTP 429 Too Many Requests` / `HTTP 503 Service Unavailable`, SDK secara otomatis membaca header respon `Retry-After` dari OneSignal.
    - SDK akan menunda eksekusi sejumlah detik yang diminta OneSignal (atau menggunakan exponential backoff), kemudian **mengulang kembali request dengan Idempotency Key yang sama persis**.
    - Dampaknya: Server OneSignal menjamin bahwa notifikasi tidak akan pernah terkirim dua kali ke HP pengguna meskipun terjadi pengulangan request akibat koneksi internet server yang putus-nyambung.
- **Penanganan Error Fatal**: Jika OneSignal merespon dengan status kode non-retryable (seperti `403 Forbidden` akibat API key salah, atau `400 Bad Request` akibat payload invalid), SDK langsung mengembalikan error tanpa mencoba ulang.

#### Tahap 4: Resolusi Alias & Penyaringan Audiens di OneSignal Cloud

- **Validasi Kredensial**: Server OneSignal memverifikasi App ID dan REST API Key yang dikirim dari backend Railway.
- **Lookup External ID**: Server OneSignal mencari rekaman subscription di database mereka yang memiliki nilai `external_id` sesuai dengan UUID yang ada pada array `include_aliases.external_id`.
- **Filtering Subscription Aktif**: OneSignal menyaring subscription yang ditemukan dengan parameter:
    - Tipe channel adalah `push` (bukan email/SMS).
    - Status subscription dalam keadaan aktif (`opted_in = true`).
    - Device token (FCM/APNs token) valid dan belum kedaluwarsa.
- **Klasifikasi Hasil oleh Backend**:
    - _Skenario Berhasil_: Jika ditemukan minimal 1 subscription aktif, OneSignal membuat notification record dan merespon `HTTP 200 OK` dengan properti `id: "<uuid-notifikasi>"`. Backend menganggap pengiriman sukses (`return nil`).
    - _Skenario Tanpa Subscriber_: Jika tidak ada satu pun user dalam batch yang sedang terdaftar/aktif (misalnya semua user logout atau belum memberi izin notifikasi), OneSignal merespon `HTTP 200 OK` dengan `id: ""` dan properti `errors`. Backend mendeteksi kondisi ini via `onesignal.IsMessageNotSent(result.Response)` dan mengembalikan error informatif untuk logging audit.

#### Tahap 5: Distribusi Melalui OS Push Gateway (FCM & APNs)

- **Transformasi Payload Native**: OneSignal Cloud mengemas ulang pesan ke dalam format protokol push native dari masing-masing penyedia sistem operasi:
    - Untuk perangkat **Android**: OneSignal mengirimkan payload JSON terenkripsi ke gateway **Google Firebase Cloud Messaging (FCM)**.
    - Untuk perangkat **iOS**: OneSignal mengirimkan payload HTTP/2 binary/JSON ke gateway **Apple Push Notification service (APNs)**.
- **Pengiriman Radio/Socket ke Perangkat**: Server FCM dan APNs memelihara koneksi socket TCP berdaya rendah (low-power background connection) ke masing-masing gawai pengguna. Ketika sinyal push masuk, gateway meneruskan paket ke device terkait secara instan.

#### Tahap 6: Penerimaan di Device, Rendering UI, & Deep-Linking di Flutter

- **Penerimaan di Level OS**: Sistem operasi Android / iOS menerima paket push dari FCM/APNs.
- **Lifecycle di Aplikasi Flutter**:
    - _Aplikasi dalam Kondisi Tertutup (Terminated / Background)_: Sistem operasi langsung menampilkan banner notifikasi di status bar / notification tray perangkat menggunakan data `headings` (judul) dan `contents` (isi).
    - _Aplikasi dalam Kondisi Terbuka (Foreground)_: Listener `OneSignal.Notifications.addForegroundWillDisplayListener` pada Flutter SDK menerima event. Developer dapat memilih apakah notifikasi tetap ditampilkan sebagai banner mengambang atau langsung memperbarui UI lokal.
- **Interaksi Pengguna (Klik Notifikasi) & Navigasi Cerdas**:
    - Ketika pengguna menyentuh notifikasi di notification tray, listener `OneSignal.Notifications.addClickListener` pada Flutter SDK akan dieksekusi.
    - Flutter membaca objek `event.notification.additionalData` yang berisi payload `data` dari backend Go:
        ```dart
        final data = event.notification.additionalData;
        final type = data?['type'];
        ```
    - Berdasarkan nilai `type`, router Flutter (GoRouter / Navigator) melakukan navigasi kontekstual:
        - Jika `type == "WEEKLY_MENU_GENERATED"`: Aplikasi membuka halaman Rencana Menu Mingguan.
        - Jika `type == "NO_PHOTO_DAILY"`: Aplikasi membuka kamera / form upload foto makanan si kecil.
        - Jika `type == "NO_GROWTH_MONTHLY"`: Aplikasi membuka form pencatatan tinggi & berat badan bulanan.
        - Jika `type == "NO_KPSP"`: Aplikasi membuka kuesioner skrining perkembangan anak (KPSP).

---

### Catatan Penting: `external_id` sebagai Jembatan Identitas

```
Database PostgreSQL (UUID) ──► OneSignal.login(userUUID) di Flutter ──► external_id tersimpan di OneSignal Cloud
            │                                                                                   ▲
            └───────────► Go Backend kirim include_aliases: {"external_id": [userUUID]} ────────┘
```

> **Prinsip Utama:**
> Backend Go tidak pernah menyimpan FCM token atau Player ID OneSignal perangkat pengguna.
> Jembatan identitas antara database kita dan OneSignal adalah **User ID (UUID)** yang dipasang di sisi Flutter menggunakan `OneSignal.login(userID)` segera setelah proses autentikasi berhasil.

---

## 5. Alur End-to-End Ekosistem Tech Stack (Flutter + Go + OneSignal + CronJob)

Bagian ini menguraikan bagaimana keempat pilar teknologi utama (**Flutter, Go Backend, OneSignal, dan CronJob**) berkolaborasi dalam satu siklus hidup terpadu dari awal hingga akhir (_full closed-loop lifecycle_).

### 5a. Siklus Hidup Ekosistem (Closed-Loop Lifecycle Diagram)

```mermaid
flowchart TD
    subgraph STACK_CRON["⏰ 1. CronJob Engine (robfig/cron v3)"]
        CJ1["Trigger Terjadwal\n(00:00 WIB / 20:00 WIB / tgl 25 / Senin)"]
        CJ2["Panic Recovery & Context Timeout\n(WithTimeout 10m)"]
        CJ1 --> CJ2
    end

    subgraph STACK_GO["⚙️ 2. Go Backend (Core Orchestrator)"]
        GO1["Evaluasi Data di DB (PostgreSQL)\n• Cek interval 7 hari\n• Cek ketiadaan data"]
        GO2["Logika Bisnis & AI Generation\n(GenerateMenu / DB Update)"]
        GO3["Pemanggilan Asinkron Notifikasi\n(goroutine + SendFunc closure)"]
        GO4["Pusher Batching & Serialization\n(chunk 2000 + format OneSignal DTO)"]
        GO1 --> GO2 --> GO3 --> GO4
    end

    subgraph STACK_ONESIGNAL["🔔 3. OneSignal Platform (Cloud Hub)"]
        OS1["Terima Request via Go SDK\n(Auto-Idempotency UUID + Auth Key)"]
        OS2["Lookup Subscriptions by external_id\n(Cari device aktif milik User ID)"]
        OS3["Hand-off ke Provider Native\n(Google FCM / Apple APNs)"]
        OS1 --> OS2 --> OS3
    end

    subgraph STACK_FLUTTER["📱 4. Flutter Mobile App (Client Interaction)"]
        FL1["Registrasi Awal / Login\n(OneSignal.login(userID))"]
        FL2["Device Menerima Push via OS Gateway\n(Render notifikasi di notification tray)"]
        FL3["Interaksi Pengguna (User Tap)\n(Ekstrak additionalData['type'])"]
        FL4["Deep-Link Contextual Navigation\n(Buka layar Menu / Foto / Growth / KPSP)"]
        FL5["Aksi Pengguna Mengirim REST API\n(POST meal photo, submit growth, dll.)"]
        FL1 -. Jembatan Identitas .-> OS2
        FL2 --> FL3 --> FL4 --> FL5
    end

    CJ2 -->|"Picu Service"| GO1
    GO4 -->|"CreateNotificationWithRetry"| OS1
    OS3 -->|"Push Signal"| FL2
    FL5 -->|"Loop Kembali ke DB"| GO1
```

### 5b. Peran dan Tanggung Jawab Masing-Masing Pilar Teknologi

| Komponen                                             | Peran Utama                                                                         | Tanggung Jawab Spesifik dalam Sistem                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| :--------------------------------------------------- | :---------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **CronJob**<br>_(robfig/cron v3)_                    | **Time-based Trigger Engine**<br>(Pemicu Waktu)                                     | • Berjalan _in-process_ di dalam binary Go di Railway (tanpa perlu serverless/cron eksternal terpisah).<br>• Menjaga sinkronisasi zona waktu resmi pada **WIB (Asia/Jakarta)**.<br>• Mengisolasi setiap tugas rutin dengan _panic recovery_ dan _context timeout_ (10 menit) agar kegagalan jadwal tidak mengganggu jalannya REST API server.<br>• Memanggil fungsi orkestrasi di service layer secara berkala.                                                                                                                                                                                                                                                        |
| **Go Backend**<br>_(Gin + Clean Architecture)_       | **Core Orchestration & Business Logic**<br>(Otak Data & Logika)                     | • Menjaga integritas data di **PostgreSQL** melalui koneksi pooling (`pgxpool.Pool`).<br>• Menjalankan logika bisnis (menentukan apakah ibu berhak dibuatkan menu baru, mencari ibu yang belum setor foto makan hari ini).<br>• Berkomunikasi dengan **AI Food Engine** untuk memproses resep nutrisi anak.<br>• Mengisolasi proses pengiriman push notification dalam _goroutine_ terpisah agar non-blocking.<br>• Memisahkan domain logika dari SDK pihak ketiga melalui kontrak closure `SendFunc`.<br>• Memecah daftar penerima ke dalam batch 2.000 user untuk efisiensi payload.                                                                                 |
| **OneSignal**<br>_(Go SDK v5 + Cloud SaaS)_          | **Audience Hub & Push Delivery Gateway**<br>(Manajemen Device & Pengiriman)         | • Membebaskan database Go dari kerumitan menyimpan dan memvalidasi token FCM/APNs perangkat.<br>• Menghubungkan satu `external_id` (User UUID) ke seluruh perangkat fisik milik pengguna tersebut.<br>• Menyediakan perlindungan **Idempotency** (menjamin tidak ada push ganda jika terjadi retry akibat gangguan sinyal).<br>• Mengatur antrean, rate-limiting, serta kepatuhan _exponential backoff_ melalui header `Retry-After`.<br>• Menerjemahkan satu format pesan umum menjadi paket native untuk **Google FCM** (Android) dan **Apple APNs** (iOS).                                                                                                          |
| **Flutter App**<br>_(OneSignal SDK + Mobile Client)_ | **Client Presentation & Contextual Deep-Link**<br>(Antarmuka & Pengalaman Pengguna) | • Memasangkan identitas pengguna saat login melalui `OneSignal.login(userID)` dan menghapusnya saat logout via `OneSignal.logout()`.<br>• Meminta izin push notification kepada pengguna dengan dialog persuasif sebelum memicu prompt native.<br>• Menerima sinyal push di berbagai status aplikasi (_foreground_, _background_, maupun _terminated_).<br>• Menangkap ketukan pengguna pada notification bar via `addClickListener`.<br>• Melakukan _deep-linking_ cerdas berdasarkan payload `data["type"]` (membuka langsung form foto makan, halaman menu, dll.).<br>• Mengirimkan kembali aksi pengguna ke REST API Go, menutup siklus interaksi (_closed-loop_). |

### 5c. Narasi Alur Kerja Terintegrasi (Step-by-Step Tech Stack Symphony)

1. **Inisialisasi & Pengikatan Identitas (Flutter ↔ OneSignal ↔ Go)**:
    - Pengguna mengunduh aplikasi Flutter dan melakukan autentikasi (login/register).
    - Backend Go memvalidasi akun dan mengembalikan User ID (UUID).
    - Flutter mengeksekusi `OneSignal.login(userUUID)`. OneSignal Cloud secara otomatis mencatat hubungan antara device token pengguna (Android/iOS) dengan `external_id = userUUID`.
    - _Hasil_: Backend tidak perlu tahu apa token FCM/APNs pengguna; backend hanya perlu tahu UUID pengguna yang ada di tabel database lokal.

2. **Deteksi Otomatis Berbasis Waktu (CronJob ➔ Go Backend)**:
    - Tepat pukul 00:00 WIB, engine `robfig/cron` di Go Backend bangun dan memicu `RunDailyMenuCron`.
    - Backend membuka koneksi ke PostgreSQL dan mengambil profil ibu yang belum memiliki menu atau menu terakhirnya sudah berumur $\ge 7$ hari.
    - Untuk setiap ibu yang memenuhi syarat, backend menghubungi AI Food Engine untuk menyusun menu makanan selama 7 hari ke depan, lalu menyimpannya ke database dan memperbarui `last_menu_generate_date`.

3. **Penyusunan & Pengiriman Pesan (Go Backend ➔ OneSignal SDK)**:
    - Setelah menu tersimpan, backend secara asinkron (_goroutine_) memanggil `NotifyWeeklyMenuGenerated(motherUserID)`.
    - Layer `pusher/onesignal.go` mengambil daftar ID (Ibu dan Caregiver terkait), membaginya ke dalam batch maksimal 2.000 penerima, lalu membentuk payload `onesignal.Notification`.
    - Menggunakan SDK resmi `onesignal-go-api/v5`, pusher mengeksekusi `CreateNotificationWithRetry`.
    - SDK secara otomatis menyertakan UUID Idempotency Key unik dan melakukan panggilan HTTP POST berotentikasi ke OneSignal REST API.
    - Jika terjadi kendala jaringan sementara, SDK secara otomatis menunggu sesuai header `Retry-After` lalu mengulang pengiriman dengan idempotency key yang sama sehingga tidak akan pernah terjadi pengiriman ganda.

4. **Penyaringan & Distribusi Cloud (OneSignal ➔ FCM/APNs)**:
    - Server OneSignal Cloud memvalidasi kredensial, kemudian mencari semua device token yang terikat pada `external_id` yang diminta dan berstatus aktif (`opted_in = true`).
    - OneSignal merespon balik ke Go Backend dengan status sukses `HTTP 200` beserta `id` notifikasi.
    - OneSignal memformat ulang payload dan memancarkannya ke gateway Google FCM untuk perangkat Android dan Apple APNs untuk perangkat iOS.

5. **Penyajian di Layar & Aksi Lanjutan (FCM/APNs ➔ Flutter ➔ Go Backend)**:
    - Sistem operasi perangkat pengguna menerima paket dari gateway push dan merender banner notifikasi di status bar gawai.
    - Ketika pengguna mengetuk notifikasi tersebut, listener `OneSignal.Notifications.addClickListener` di Flutter aktif.
    - Flutter mengekstrak data JSON metadata:
        ```dart
        final eventType = event.notification.additionalData?['type'];
        ```
    - Aplikasi secara otomatis melakukan routing navigasi, membawa pengguna langsung ke halaman yang bersangkutan (misalnya halaman Rencana Menu Mingguan).
    - Pengguna melihat menu makanan barunya, lalu menyiapkan masakan dan mengunggah foto makanan si kecil ke REST API Go.
    - Database diperbarui, dan siklus kembali siap untuk evaluasi cron job berikutnya!

### 5d. Variasi Kasus Korelasi Komponen (Matriks Skenario Nyata)

Dalam kenyataan operasional sehari-hari, sistem tidak selalu menjalankan siklus penuh yang melibatkan keempat komponen sekaligus. Berikut adalah 5 variasi korelasi skenario yang terjadi di dalam arsitektur Nusagizi:

| Skenario                                          | CronJob | Go Backend | OneSignal |   Flutter    | Karakteristik Alur                                                                                                                                   |
| :------------------------------------------------ | :-----: | :--------: | :-------: | :----------: | :--------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Case 1: Normal Interaksi Data (CRUD)**          |   ❌    |     ✅     |    ❌     |      ✅      | Interaksi standar aplikasi (~90% lalu lintas harian). Pengguna membaca data atau menyimpan catatan tanpa keterlibatan jadwal atau push notification. |
| **Case 2: Event-Driven / Instant Push**           |   ❌    |     ✅     |    ✅     |      ✅      | Notifikasi real-time yang dipicu langsung oleh aksi pengguna (mis. pembuatan menu perdana saat onboarding registrasi anak).                          |
| **Case 3: Evaluasi Terjadwal Nihil Target**       |   ✅    |     ✅     |    ❌     |      ❌      | CronJob berjalan sesuai jadwal, Go mengevaluasi database namun tidak ada data yang memenuhi kriteria pengiriman (kondisi pasif).                     |
| **Case 4: Notifikasi Terjadwal Tanpa Respon**     |   ✅    |     ✅     |    ✅     | ⚠️ _(pasif)_ | Push reminder terkirim dan mendarat di notification tray HP pengguna, namun pengguna tidak membuka atau mengabaikan notifikasi tersebut.             |
| **Case 5: Siklus Penuh Tertutup (Full Symphony)** |   ✅    |     ✅     |    ✅     |      ✅      | Alur tertutup sempurna: Pemicu waktu ➔ Evaluasi & AI ➔ Push notification ➔ Interaksi pengguna di Flutter ➔ Pembaruan data di backend.                |

---

#### Uraian Mendalam Tiap Kasus

#### 1. Case 1: Flutter ↔ Go Saja (Tanpa CronJob & Tanpa OneSignal)

- **Karakteristik**: Alur sinkron _request-response_ standar melalui REST API HTTPS.
- **Diagram Alur**:

    ```mermaid
    sequenceDiagram
        autonumber
        actor User as Pengguna (Ibu)
        participant F as 📱 Flutter App
        participant G as ⚙️ Go Backend
        participant DB as 🗄️ PostgreSQL

        User->>F: Buka menu / isi data tumbuh kembang
        F->>G: HTTPS Request (misal: GET /menus/today atau POST /child-growth)
        G->>DB: Query / Insert data
        DB-->>G: Data berhasil disimpan/dibaca
        G-->>F: HTTP 200 OK (JSON response)
        F-->>User: Tampilan layar diperbarui secara instan
        Note over F,G: In-band HTTP response, tidak membutuhkan push notification
    ```

- **Contoh Kasus**:
    - Pengguna membuka aplikasi untuk melihat rekomendasi menu hari ini (`GET /menus/today`).
    - Ibu mengisi formulir catatan tumbuh kembang anak (`POST /child-growth`).
    - Pengguna memperbarui nama atau nomor telepon pada profil (`PUT /users/profile`).
- **Mengapa Komponen Lain Tidak Terlibat?**
    - **CronJob**: Tidak diperlukan karena pemicu datang langsung dari pengguna saat menggunakan aplikasi secara aktif, bukan dari timer berkala.
    - **OneSignal**: Tidak diperlukan karena informasi yang diminta langsung dikembalikan dalam body response JSON HTTP saat itu juga (_in-band response_), sehingga tidak memerlukan saluran notifikasi pihak ketiga (_out-of-band delivery_).

#### 2. Case 2: Flutter ↔ Go ↔ OneSignal (Tanpa CronJob)

- **Karakteristik**: Notifikasi berbasis peristiwa (_Event-Driven Immediate Push_) yang dipicu secara langsung oleh aksi pengguna di aplikasi.
- **Diagram Alur**:

    ```mermaid
    sequenceDiagram
        autonumber
        actor User as Pengguna (Ibu)
        participant F as 📱 Flutter App
        participant G as ⚙️ Go Backend
        participant DB as 🗄️ PostgreSQL
        participant AI as 🤖 AI Food Engine
        participant OS as 🔔 OneSignal
        participant Tray as 📲 HP Ibu (Notification Tray)

        User->>F: Tambah anak pertama (POST /children)
        F->>G: Request registrasi anak
        G->>DB: Simpan data anak
        G-->>F: 201 Created (respon instan ke UI Flutter)

        Note over G: Background Goroutine (TriggerIfNeeded)
        G->>AI: Generate menu 7 hari pertama
        AI-->>G: Data racikan menu nutrisi
        G->>DB: Simpan menu & update last_menu_generate_date
        G->>OS: SendFunc -> CreateNotificationWithRetry
        OS->>Tray: Push Banner: "Menu pertama si kecil telah siap!"
        Note over G,OS: Event-driven push tanpa menunggu jadwal cron tengah malam
    ```

- **Contoh Kasus**:
    - **Onboarding Anak Pertama**: Ibu pertama kali mendaftarkan profil anaknya (`POST /children`).
    - Handler mendeteksi bahwa profil belum memiliki menu awal (`TriggerIfNeeded`).
    - Go Backend memicu pembuatan menu secara asinkron di latar belakang, lalu segera memanggil `pusher` untuk mengirim push notification ke HP ibu: _"Menu pertama si kecil telah siap!"_.
    - **Undangan Caregiver**: Ibu menambahkan caregiver baru, backend mengirimkan notifikasi konfirmasi ke perangkat sang caregiver.
- **Mengapa CronJob Tidak Terlibat?**
    - Pengguna tidak boleh menunggu hingga pukul 00:00 WIB tengah malam hanya untuk mendapatkan menu pertamanya. Pemicu datang dari request HTTP pengguna, bukan dari waktu terjadwal.

#### 3. Case 3: CronJob ↔ Go Saja (Tanpa OneSignal & Tanpa Flutter)

- **Karakteristik**: Pemindaian berkala di latar belakang (_Background Polling/Evaluation_) yang menghasilkan nol target (_zero match_).
- **Diagram Alur**:

    ```mermaid
    sequenceDiagram
        autonumber
        participant CJ as ⏰ CronJob Engine (00:00 WIB)
        participant G as ⚙️ Go Backend
        participant DB as 🗄️ PostgreSQL
        participant OS as 🔔 OneSignal
        participant F as 📱 Flutter App

        CJ->>G: RunDailyMenuCron()
        G->>DB: GetAllForMenuCron()
        DB-->>G: Daftar profil ibu
        Note over G: Evaluasi setiap profil:<br/>last_menu_generate_date < 7 hari (belum jatuh tempo)
        Note over G: Loop selesai dalam hitungan ms (Zero eligible mother)
        Note over OS,F: OneSignal tidak dipanggil, kuota hemat, perangkat user tenang
    ```

- **Contoh Kasus**:
    - Tepat pukul 00:00 WIB, engine CronJob bangun dan memicu `RunDailyMenuCron`.
    - Go Backend mengeksekusi query `GetAllForMenuCron(ctx)` ke database PostgreSQL.
    - Backend mengevaluasi kolom `last_menu_generate_date`. Ternyata seluruh ibu di sistem sudah dibuatkan menu 2 atau 3 hari yang lalu (belum ada satu pun ibu yang mencapai selang $\ge 7$ hari).
    - Loop selesai dalam hitungan milidetik tanpa memanggil service pembuatan menu atau notifikasi.
- **Mengapa Komponen Lain Tidak Terlibat?**
    - **OneSignal**: Tidak dipanggil sama sekali karena kondisi kriteria notifikasi tidak terpenuhi, mencegah spam notifikasi kosong dan menghemat kuota API request.
    - **Flutter**: Pengguna sedang beristirahat dan perangkat tidak menerima gangguan sinyal radio/jaringan apa pun.

#### 4. Case 4: CronJob ↔ Go ↔ OneSignal (Flutter Pasif / Tanpa Aksi Balik)

- **Karakteristik**: Notifikasi berhasil dikirimkan ke perangkat pengguna, namun loop interaksi berhenti di level sistem operasi perangkat (_One-Way Broadcast_).
- **Diagram Alur**:

    ```mermaid
    sequenceDiagram
        autonumber
        participant CJ as ⏰ CronJob Engine (20:00 WIB)
        participant G as ⚙️ Go Backend
        participant DB as 🗄️ PostgreSQL
        participant OS as 🔔 OneSignal
        participant Tray as 📲 System Tray (Android/iOS)
        actor User as Pengguna (Ibu)
        participant F as 📱 Flutter App

        CJ->>G: RemindNoPhoto()
        G->>DB: UsersWithoutPhotoToday()
        DB-->>G: 150 User IDs
        G->>OS: CreateNotificationWithRetry (batch chunking)
        OS->>Tray: Push Banner: "Bunda, jangan lupa catat foto makan si kecil!"
        Note over Tray,User: Notifikasi muncul di status bar HP, namun ibu sedang sibuk
        Note over F,G: Flutter tidak dibuka -> tidak ada HTTP balik -> status DB tetap kosong
    ```

- **Contoh Kasus**:
    - Pukul 20:00 WIB, CronJob pengingat foto makan malam (`remind_no_photo`) dijalankan.
    - Go mendeteksi 150 ibu yang belum mengunggah foto makanan hari ini dan mengirimkan push via OneSignal.
    - OneSignal berhasil meneruskan pesan ke gateway FCM/APNs, dan banner notifikasi muncul di notification bar gawai ibu.
    - Namun, ibu sedang sibuk atau memilih untuk tidak membuka notifikasi tersebut pada malam itu.
- **Mengapa Siklus Tidak Menutup?**
    - OneSignal Flutter SDK menerima push secara teknis di latar belakang OS, tetapi pengguna tidak mengetuk notifikasi tersebut (`addClickListener` tidak terpicu).
    - Tidak ada request HTTP balasan yang dikirim ke REST API Go.
    - Status di database tetap "belum ada foto", sehingga siklus berhenti sebagai siaran satu arah (_one-way broadcast_).

#### 5. Case 5: Full Cycle Terpadu: CronJob ↔ Go ↔ OneSignal ↔ Flutter (Siklus Tertutup Sempurna)

- **Karakteristik**: Siklus lengkap di mana otomasi sistem berhasil menggerakkan perilaku pengguna dan memutakhirkan kembali status basis data sistem (_Full Closed-Loop Automation_).
- **Diagram Alur**:

    ```mermaid
    sequenceDiagram
        autonumber
        participant CJ as ⏰ CronJob (00:00 WIB)
        participant G as ⚙️ Go Backend
        participant DB as 🗄️ PostgreSQL
        participant AI as 🤖 AI Engine
        participant OS as 🔔 OneSignal
        actor User as Pengguna (Ibu)
        participant F as 📱 Flutter App
        participant R2 as ☁️ Cloudflare R2

        CJ->>G: RunDailyMenuCron()
        G->>DB: GetAllForMenuCron() -> Ibu Ani eligible (>= 7 hari)
        G->>AI: GenerateMenu()
        AI-->>G: Data menu nutrisi 7 hari
        G->>DB: Simpan menu & update last_menu_generate_date
        G->>OS: CreateNotificationWithRetry(external_id: Ani)
        OS->>User: Push Banner: "Menu Minggu Ini Sudah Siap!"

        User->>F: Ketuk notifikasi di HP
        F->>F: addClickListener -> Deep-link ke halaman Menu
        User->>F: Masak lalu unggah foto makanan
        F->>G: POST /child-nutrition/photos (upload foto)
        G->>R2: Simpan berkas gambar
        G->>DB: Catat entri foto makan hari ini
        Note over G,DB: Siklus tertutup: Cron jam 20:00 WIB nanti tidak akan mengirim reminder ke Ibu Ani!
    ```

- **Contoh Kasus**:
    1. **Pemicu Waktu**: Pukul 00:00 WIB hari Minggu, CronJob memicu evaluasi menu mingguan.
    2. **Evaluasi & Komputasi**: Go Backend menemukan Ibu "Ani" telah mencapai hari ke-7 sejak menu terakhirnya. Backend memanggil AI Food Engine, menyimpan racikan menu 7 hari baru ke database PostgreSQL, dan mengupdate `last_menu_generate_date = hari ini`.
    3. **Penyiaran Asinkron**: Backend mendelegasikan push notification ke `pusher/onesignal.go`, lalu OneSignal mengirimkan sinyal ke FCM/APNs.
    4. **Penerimaan & Interaksi**: Pagi harinya, Ibu Ani melihat notifikasi _"Menu Minggu Ini Sudah Siap!"_ di HP-nya dan mengetuk notifikasi tersebut.
    5. **Deep-Linking**: Flutter SDK menangkap event tap, membaca payload `data: {"type": "WEEKLY_MENU_GENERATED"}`, dan langsung mengarahkan tampilan ke halaman Detail Menu Mingguan.
    6. **Aksi Penutup Siklus**: Ibu Ani memasak menu hari pertama, lalu memotret makanannya dan menekan tombol simpan di aplikasi Flutter (`POST /child-nutrition/photos`).
    7. **Pembaruan Basis Data**: Go Backend menerima unggahan foto, menyimpannya ke Cloudflare R2, dan mencatat riwayat makan di PostgreSQL.
    8. **Dampak ke Cron Berikutnya**: Ketika CronJob pengingat foto jam 20:00 WIB berjalan malam nanti, Ibu Ani sudah tercatat memiliki foto makan hari ini, sehingga ia **tidak akan menerima** notifikasi teguran. Siklus tertutup dengan sempurna dan adaptif!

---

## 6. Implementasi Pusher (`internal/pusher/onesignal.go`)

```mermaid
flowchart TD
    A["SendFunc dipanggil\n(userIDs, Notif)"] --> B{userIDs kosong\natau credentials kosong?}
    B -- Ya --> Z["return nil (no-op)"]
    B -- Tidak --> C["Bagi userIDs per batch\n(maks. 2000 per request)"]
    C --> D["buildNotification:\n• app_id\n• target_channel: push\n• include_aliases: external_id\n• headings (en + id)\n• contents (en + id)\n• data: {type, ...extra}"]
    D --> E["CreateNotificationWithRetry\n(SDK handles retry + idempotency key)"]
    E -- "id terisi" --> F["return nil (sukses)"]
    E -- "id kosong" --> G["return error (no subscribers)"]
    E -- "error jaringan/429/503" --> H["SDK retry otomatis\n(maks. 3x, hormati Retry-After)"]
    H --> E
```

### Fitur Bawaan SDK yang Dimanfaatkan

| Fitur                 | Mekanisme                                                        |
| --------------------- | ---------------------------------------------------------------- |
| **Idempotency**       | SDK auto-generate `idempotency_key` (UUID) per request           |
| **Retry otomatis**    | Retry 3x untuk HTTP 429 / 503 / network error                    |
| **Retry-After**       | SDK menghormati header `Retry-After` dari OneSignal              |
| **Dedup server-side** | Server OneSignal menolak kirim ulang jika key sama dalam 30 hari |

---

## 7. Alur Registrasi & Siklus Sesi Akun di Flutter

Bagian ini menjelaskan bagaimana Flutter mengelola identitas pengguna di OneSignal, termasuk penanganan penting untuk skenario **satu perangkat digunakan oleh beberapa akun bergantian (Multi-Account on Single Device)**.

### 7a. Alur Registrasi Awal (First-Time Login)

```mermaid
sequenceDiagram
    participant User as Pengguna
    participant F as Flutter App
    participant OS as OneSignal SDK
    participant GO as Go Backend

    User->>F: Buka app / login
    F->>F: OneSignalService.initialize()
    F->>OS: OneSignal.login(externalId = userID)
    Note over OS: Subscriptions user dikaitkan\nke external_id (= UUID user di DB)
    User->>F: Menerima dialog izin notifikasi
    F->>OS: OneSignal.Notifications.requestPermission()
    OS-->>F: granted / denied

    Note over GO,OS: Saat backend mengirim notifikasi,\nOneSignal mencari subscription\nbased on external_id
    GO->>OS: CreateNotification\n(include_aliases.external_id = [uuid])
    OS-->>F: Push notification diterima
```

### 7b. Skenario Multi-Akun pada Satu Perangkat (Account Switching & Data Isolation)

Seringkali dalam satu ponsel pintar (misalnya ponsel keluarga), seorang ibu logout lalu anggota keluarga lain (ayah/caregiver) login dengan akun berbeda di HP yang sama.

#### Bagaimana OneSignal Menangani Satu Device dengan Banyak User ID?

1. **Satu Device Token = Tepat Satu External ID Aktif**:
   Pada satu waktu, sebuah physical device token (FCM token di Android atau APNs token di iOS) **hanya dapat terikat ke tepat satu `external_id`**.
2. **Re-binding Otomatis**:
   Ketika `OneSignal.login("user-B-uuid")` dipanggil di perangkat yang sebelumnya dipakai oleh `user-A`, server OneSignal Cloud secara otomatis **memutuskan (un-link)** ikatan device token tersebut dari User A dan **mengikatkannya (re-link)** ke User B.
3. **Pencegahan Kebocoran Data (Data Leak Prevention)**:
   Setelah re-binding, jika Go Backend mengirim notifikasi ke `include_aliases: {"external_id": ["user-A-uuid"]}`, OneSignal Cloud **tidak akan lagi meneruskannya ke perangkat tersebut** karena device token-nya sudah sah menjadi milik User B.

#### Diagram Transisi Sesi Multi-Akun

```mermaid
sequenceDiagram
    autonumber
    actor UserA as Ibu Ani (User A)
    actor UserB as Ayah Budi (User B)
    participant F as 📱 Flutter App
    participant OS as 🔔 OneSignal Cloud
    participant GO as ⚙️ Go Backend

    Note over F,OS: Fase 1: Ibu Ani Login & Aktif
    UserA->>F: Login Akun Ibu Ani
    F->>OS: OneSignal.login("uuid-ani")
    Note over OS: Device Token HP [TOKEN-123] ──► Terikat ke "uuid-ani"
    GO->>OS: Push ke "uuid-ani" (Menu Siap)
    OS->>F: Push diterima oleh Ibu Ani ✅

    Note over F,OS: Fase 2: Logout (Pelepasan Ikatan)
    UserA->>F: Tekan Logout
    F->>OS: OneSignal.logout()
    Note over OS: Device Token HP [TOKEN-123] ──► Menjadi Anonim (Unlinked dari "uuid-ani")

    Note over F,OS: Fase 3: Ayah Budi Login di HP yang Sama
    UserB->>F: Login Akun Ayah Budi
    F->>OS: OneSignal.login("uuid-budi")
    Note over OS: Device Token HP [TOKEN-123] ──► Sekarang Terikat ke "uuid-budi"

    Note over F,GO: Fase 4: Uji Isolasi Data
    GO->>OS: Push terjadwal ke "uuid-ani"
    Note over OS: Token [TOKEN-123] bukan lagi milik Ani!
    OS--x F: Push TIDAK terkirim ke HP ini 🚫 (Aman dari kebocoran data)

    GO->>OS: Push ke "uuid-budi"
    OS->>F: Push diterima oleh Ayah Budi ✅
```

#### Aturan Wajib di Sisi Frontend Flutter:

- **Wajib Panggil `OneSignal.logout()` saat Pengguna Logout**:
  Sebelum membersihkan cache lokal dan mengarahkan navigasi ke layar login, Flutter wajib mengeksekusi `await OneSignal.logout()`. Ini memastikan device token langsung dilepas dan tidak ada notifikasi tertunda milik user lama yang mendarat di HP.
- **Wajib Panggil `OneSignal.login(userID)` segera setelah Login/Token Refresh**:
  Pastikan `userID` yang diteruskan adalah UUID resmi dari database PostgreSQL, bukan access token atau email.

---

## 8. Environment Variables yang Dibutuhkan

| Variable                 | Digunakan di       | Keterangan                            |
| ------------------------ | ------------------ | ------------------------------------- |
| `ONESIGNAL_APP_ID`       | `pusher.NewSender` | App ID dari dashboard OneSignal       |
| `ONESIGNAL_REST_API_KEY` | `pusher.NewSender` | REST API Key dari dashboard OneSignal |
| `DATABASE_URL`           | `repository/*`     | Connection string PostgreSQL          |
| `AUTH0_DOMAIN`           | Auth middleware    | Domain Auth0 tenant                   |
| `AUTH0_AUDIENCE`         | Auth middleware    | Auth0 API audience                    |
| `R2_*`                   | `imageSvc`         | Cloudflare R2 credentials             |

---

## 9. Deployment Stack

```
Railway (Go Backend + PostgreSQL)
    ├── Go binary (cmd/api/main.go)
    ├── PostgreSQL database
    └── Env vars (Railway dashboard)

OneSignal (SaaS)
    └── Push delivery → FCM (Android) / APNs (iOS)

Flutter App
    └── Distributed via Google Play / App Store
```

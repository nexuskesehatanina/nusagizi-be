# Rancangan Load Testing dengan Grafana k6 — NusaGizi Backend (`nusagizi_be`)

> **Status:** Draft Revisi (Pra-Implementasi)
> **Jenis pengujian:** _Load testing_ saja (tanpa stress, spike, atau soak testing)
> **Target sistem:** `nusagizi_be` (Go + Gin + PostgreSQL `pgx/v5`) dan layanan rekomendasi FastAPI
> **Tools:** Grafana k6 (dengan web dashboard bawaan k6)
> **Acuan dokumen:** Proposal Skripsi subbab 3.8.5 (Tabel 3.7) dan Template Laporan PKL Tabel 5.19

---

## 1. Tujuan dan Scope

### 1.1 Tujuan

Mengukur kinerja backend NusaGizi pada **expected load**, yaitu beban yang mewakili kondisi penggunaan yang diharapkan, dengan parameter yang sama seperti Tabel 3.7 proposal:

1. **Response time** (avg, p95, dan p99).
2. **Throughput** (_requests per second_ / RPS yang berhasil dilayani terhadap target load).
3. **Error rate** (persentase request gagal).
4. **Stability** selama fase hold (response time tidak terus memburuk, tidak ada _dropped iterations_, dan penggunaan CPU/RAM container tidak mencapai limit).

### 1.2 In Scope

Endpoint terpilih yang mewakili empat skenario pada Tabel 5.19 template laporan (dashboard pertumbuhan, simpan pengukuran, menu AI, foto jurnal), ditambah satu skenario aktivitas harian sebagai _background load_.

### 1.3 Out of Scope

| Hal                                                                                                                                                        | Alasan                                                                                                                                                                                                      |
| :--------------------------------------------------------------------------------------------------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Stress, spike, dan soak testing                                                                                                                            | Diputuskan tidak dilakukan pada rancangan ini.                                                                                                                                                              |
| Auth0 (login, `POST /confirm-email`, `POST /onboarding`)                                                                                                   | Layanan pihak ketiga; dikecualikan sesuai batasan template (Bab I, poin 5). Rawan HTTP 429. Validasi JWT RS256 memakai **public key RSA lokal** (bagian 4.4), sehingga tidak ada akun yang dibuat di Auth0. |
| Cloudflare R2 (upload file biner)                                                                                                                          | Layanan pihak ketiga; k6 tidak melakukan `PUT` ke URL hasil presign.                                                                                                                                        |
| OneSignal                                                                                                                                                  | Dinonaktifkan di staging (`ONESIGNAL_APP_ID` dan `ONESIGNAL_REST_API_KEY` dikosongkan).                                                                                                                     |
| Endpoint destruktif (`DELETE /user`, `DELETE /children/:child_id`, `POST /menu/skip-today`, `POST /checkin/validate`, `DELETE /caregiver-engagements/:id`) | Merusak state data uji.                                                                                                                                                                                     |
| `PATCH` dan `DELETE /growth-reports/:child_growth_report_id`                                                                                               | Handler membaca `c.Param("child_id")` yang tidak ada pada route (`cmd/api/main.go`), sehingga selalu `400`. Dicatat sebagai temuan endpoint testing, bukan target load test.                                |

> **Catatan sinkronisasi:** Proposal (subbab 1.3, 1.5, 3.8.5) dan template (subbab 1.5 poin 5, 3.9) masih menyebut stress dan soak testing. Bila scope diputuskan hanya load testing, kalimat pada dokumen tersebut perlu disesuaikan.

---

## 2. Temuan Teknis dari Codebase yang Mempengaruhi Desain

Temuan berikut menjadi dasar desain skenario dan bahan analisis hasil. Rujukan berupa path relatif repo pada commit `[ISI: hash commit]`.

| Komponen                      | Kondisi Saat Ini                                                                                                                                              | Rujukan                                                                                                                                                        | Implikasi bagi Load Test                                                                                                                                                                                                           |
| :---------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------ | :------------------------------------------------------------------------------------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Container backend (prod)      | CPU `0.8`, RAM `256M`, `GIN_MODE=release`                                                                                                                     | `docker-compose.prod.yml`                                                                                                                                      | Staging memakai `0.8 CPU / 1G` (RAM lebih besar dari produksi); perbedaan dicatat sebagai limitation (bagian 9).                                                                                                                   |
| Container PostgreSQL          | `postgres:16-alpine`, CPU `0.8`, RAM `512M`                                                                                                                   | `docker-compose.yml`                                                                                                                                           | Gunakan database staging yang terpisah dari produksi.                                                                                                                                                                              |
| Connection pool DB            | `pgxpool.NewWithConfig` tanpa `MaxConns`/`MinConns`                                                                                                           | `internal/database/postgres.go`                                                                                                                                | Default `pgxpool` adalah `max(4, jumlah CPU)`; berpotensi menjadi bottleneck (query queueing); gejalanya terlihat sebagai response time yang naik pada fase hold.                                                                  |
| Timeout server                | `ReadTimeout 15s`, `WriteTimeout 15s`, `IdleTimeout 60s`                                                                                                      | `cmd/api/main.go`                                                                                                                                              | Timeout client ke FastAPI adalah 60s, lebih besar dari `WriteTimeout`. Dicatat sebagai observasi pada skenario menu AI.                                                                                                            |
| Middleware                    | `gin.Default()` (access log per request)                                                                                                                      | `cmd/api/main.go`                                                                                                                                              | Menambah overhead I/O; diperhitungkan saat analisis CPU.                                                                                                                                                                           |
| Autentikasi                   | Validasi JWT RS256 via JWKS dari `https://<AUTH0_DOMAIN>/` (skema `https://` hardcoded, cache 5 menit) dan `GetUserBySub` ke database pada **setiap request** | `internal/middleware/auth.middleware.go`, `internal/auth/validator.go`, `internal/auth/auth0client/jwks_verifier.go`, `internal/repository/user_repository.go` | Setiap request menambah satu query ke tabel `users`. Pada mode load test staging (env `LOADTEST_PUBLIC_KEY_B64`), `validator.go` membaca public key RSA lokal dan `NewIDTokenVerifier` di `cmd/api/main.go` dilewati saat startup. |
| `GET /dashboard/children`     | 4 `LEFT JOIN LATERAL` + kalkulasi Z-score WHO di Go                                                                                                           | `internal/repository/dashboard_repository.go`                                                                                                                  | Hotspot read. Dugaan perlunya composite index `(child_id, created_at DESC)` hanya dapat dibuktikan pada data berukuran realistis (lihat bagian 4.3).                                                                               |
| `PATCH /recipes/:id/complete` | Update porsi, makro harian, dan `streak_days`                                                                                                                 | `internal/services`                                                                                                                                            | Hotspot write; hindari banyak VU pada satu `child_id` yang sama (row-level lock contention).                                                                                                                                       |

---

## 3. Skenario dan Pemetaan ke Tabel 5.19 Template

Tabel 5.19 template memuat empat skenario. Seluruhnya dipetakan sebagai _scenario_ k6, ditambah satu skenario _background load_ agar server menerima campuran traffic yang realistis.

| Kode   | Skenario (Tabel 5.19)              | Alur Request                                                                                                                                                                                                                                                                | Catatan                                                                                                                                                    |
| :----- | :--------------------------------- | :-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **S1** | Memuat dashboard pertumbuhan       | `GET /user` → `GET /dashboard/children` → `GET /children/:child_id/growth-reports/latest` → `GET /children/:child_id/growth-analyses?analysis_type=weight_for_age&age_range=0-24`                                                                                           | Heavy read (lateral join + WHO LMS).                                                                                                                       |
| **S2** | Menyimpan pengukuran baru          | `POST /children/:child_id/growth-reports` → `GET /children/:child_id/growth-reports/latest`                                                                                                                                                                                 | Write. Tanggal ukur divariasikan agar tidak ditolak karena duplikasi; diverifikasi saat dry run.                                                           |
| **S3** | Membuat menu AI (FastAPI)          | `POST /menu/generate/from-child`                                                                                                                                                                                                                                            | Memanggil FastAPI **asli** (layanan milik sendiri, berbasis aturan / _rule-based_). Arrival rate rendah.                                                   |
| **S4** | Mengunggah foto jurnal             | `POST /images/presign-upload` → `POST /images/confirm`                                                                                                                                                                                                                      | Hanya endpoint backend; upload file ke R2 tidak diukur. Pastikan `confirm` tidak melakukan network call ke R2; bila ya, keluarkan dari skenario dan catat. |
| **L**  | Aktivitas harian (background load) | `GET /children` → `GET /children/:child_id/nutrition/today?date=` → `GET /recipes/:recipe_id` → `PATCH /recipes/:recipe_id/complete` (porsi bergilir `0.33`, `0.66`, `1`, `0`) → `PATCH /recipes/:recipe_id/bookmark` → `GET /notifications/latest` → `GET /profile/alarms` | Sekitar seperempat iteration memakai token pengasuh.                                                                                                       |

Setiap iteration memberi _think time_ acak 1–3 detik antar request untuk meniru jeda antar-screen pada aplikasi mobile.

---

## 4. Workload Model, Test Data, dan Authentication

### 4.1 Penentuan Target Load

Target load tidak ditetapkan sembarang, melainkan diturunkan dari pola pemakaian yang diharapkan: _peak traffic_ terjadi sesaat setelah notifikasi alarm waktu makan (`07:00`, `10:00`, `12:00`, `15:00`, `18:00 WIB`) ketika banyak ibu dan pengasuh membuka aplikasi hampir bersamaan.

| Parameter                                                               | Nilai Awal (Asumsi)                 | Keterangan                                                 |
| :---------------------------------------------------------------------- | :---------------------------------- | :--------------------------------------------------------- |
| Daily Active Users (DAU)                                                | `1.000` (ditetapkan)                | Dapat diubah lewat `-e DAU=...`.                           |
| Persentase user yang membuka aplikasi pada window 5 menit setelah alarm | `20%`                               | Asumsi peak.                                               |
| Jumlah session pada window peak                                         | `1.000 × 20% = 200` session         |                                                            |
| Arrival rate session                                                    | `200 / 5 menit = 40 session/menit`  | Dipakai sebagai rate pada executor `ramping-arrival-rate`. |
| Durasi rata-rata satu session                                           | ± `60 detik`                        | Termasuk think time.                                       |
| Concurrent users                                                        | `(40/60 per detik) × 60 detik ≈ 40` | Little's Law: `N = λ × W`.                                 |

Pembagian 40 session/menit antar skenario:

| Skenario                 | Proporsi | Arrival rate (iterations/min) |
| :----------------------- | :------- | :---------------------------- |
| S1 Dashboard pertumbuhan | 40%      | 16                            |
| L Aktivitas harian       | 40%      | 16                            |
| S2 Simpan pengukuran     | 10%      | 4                             |
| S3 Menu AI               | 5%       | 2                             |
| S4 Foto jurnal           | 5%       | 2                             |
| **Total**                | **100%** | **40**                        |

DAU `1.000` adalah target yang ditetapkan. Persentase peak (`20%`) dan durasi session adalah asumsi, dan ditulis sebagai asumsi di laporan.

### 4.2 Executor dan Durasi

Seluruh skenario memakai executor `ramping-arrival-rate` (_open model_) agar throughput ditentukan oleh target load, bukan oleh seberapa cepat server merespons.

| Fase              | Durasi       | Keterangan                                                      |
| :---------------- | :----------- | :-------------------------------------------------------------- |
| Ramp-up (warm-up) | 2 menit      | Dari 0 ke arrival rate target.                                  |
| Hold              | 10 menit     | **Analysis window** utama; angka laporan diambil dari fase ini. |
| Ramp-down         | 1 menit      |                                                                 |
| **Total**         | **13 menit** |                                                                 |

### 4.3 Test Data

- **Database staging** (terpisah dari produksi) di-restore dari seed sebelum **setiap** run. Backup data staging terlebih dahulu bila ada data yang perlu dipertahankan.
- **Volume realistis**: sekitar `1.000` pasangan ibu–anak (sama dengan DAU), masing-masing dengan riwayat pertumbuhan, laporan KPSP, menu 7 hari, resep, dan bookmark. Volume kecil tidak akan menampakkan biaya `LEFT JOIN LATERAL` dan efek index.
- **Akun uji**: `40` akun ibu (sama dengan jumlah concurrent users, sehingga tidak ada dua session bersamaan yang memukul anak yang sama) dan `10` akun pengasuh yang terhubung via `caregiver_engagements`.
- **Pemilihan akun**: berdasarkan `exec.scenario.iterationInTest % users.length` (stabil pada executor arrival-rate, tidak bergantung pada ID VU).
- Kolom `auth0_id` pada seed (`seed-loadtest.sql`) harus sama dengan klaim `sub` pada token uji: `auth0|loadtest-mother-01` s/d `40` dan `auth0|loadtest-caregiver-01` s/d `10`. Email dan username pada seed juga disamakan dengan klaim token agar tidak bentrok dengan constraint unique.
- Parameter `date=YYYY-MM-DD` mengikuti hari run dan menu 7 hari harus mencakup tanggal tersebut.

### 4.4 Authentication (JWT RS256 dengan Public Key Lokal)

Pengujian **tidak membuat akun apa pun di Auth0**. Token dibuat sendiri dengan kunci privat RSA, dan backend tetap melakukan validasi JWT RS256 penuh menggunakan **public key RSA lokal** melalui penyesuaian minimal khusus mode load test staging (`LOADTEST_PUBLIC_KEY_B64` pada `internal/auth/validator.go` dan melewati `NewIDTokenVerifier` pada `cmd/api/main.go`).

Mekanisme:

1. Sepasang kunci RSA 2048-bit dibuat sekali (private key tetap di laptop, git-ignored; public key PEM di-encode Base64 1-baris dan dipasang ke env `LOADTEST_PUBLIC_KEY_B64` pada `.env.staging`).
2. `backend-staging` sudah memiliki dukungan env `LOADTEST_PUBLIC_KEY_B64` (hanya aktif bila `APP_ENV=staging`), lalu di-recreate.
3. 50 token RS256 (40 ibu, 10 pengasuh) ditandatangani dengan kunci privat dan disimpan di `load-tests/data/test-tokens.json` (git-ignored). k6 membaca token saat tahap `init`.

Syarat klaim token:

| Klaim                                                                 | Nilai                                                               |
| :-------------------------------------------------------------------- | :------------------------------------------------------------------ |
| `iss`                                                                 | `https://<AUTH0_DOMAIN>/` (diakhiri `/`)                            |
| `aud`                                                                 | Sama dengan `AUTH0_AUDIENCE` staging                                |
| `sub`                                                                 | Sesuai seed (bagian 4.3)                                            |
| `iat`                                                                 | ± 5 menit ke belakang, untuk menghindari selisih jam laptop dan VPS |
| `exp`                                                                 | Sekarang + 24 jam                                                   |
| `https://api.nusagizi.com/email`, `https://api.nusagizi.com/username` | Sama dengan data seed                                               |

Klaim lain yang dibaca middleware harus dicocokkan lewat dry run: `GET /user` harus menghasilkan `200`.

Catatan:

- Generator token adalah alat bantu persiapan, bukan alat ukur.
- Langkah operasional lengkap ada di `START_LOAD_TEST.md`.
- Setelah pengujian selesai, env `LOADTEST_PUBLIC_KEY_B64` dihapus dari `.env.staging`, `backend-staging` di-recreate (tanpa perlu revert kode/image), dan kunci privat serta token dihapus.

### 4.5 Layanan Eksternal

- **FastAPI**: dipakai yang asli, memakai instance FastAPI staging (`AI_SERVICE_BASE_URL` sudah diarahkan ke staging). Layanan ini _rule-based_ sehingga tidak ada biaya per call, dan skenario S3 hanya 2 iterations/min.
- **OneSignal**: dinonaktifkan seperti pada bagian 1.3.

---

## 5. Arsitektur Pengujian dan Output

```mermaid
flowchart LR
    subgraph Laptop["Laptop (load generator)"]
        K6["Grafana k6<br/>(+ web dashboard bawaan)"]
    end
    subgraph VPS["VPS (staging)"]
        API["NusaGizi Backend<br/>(Go + Gin)"]
        DB[("PostgreSQL 16<br/>(database staging)")]
        AI["FastAPI (staging)"]
    end
    K6 -->|"HTTPS"| API
    API -->|"pgxpool"| DB
    API -->|"HTTP"| AI
```

### 5.1 Output dan Konfigurasi k6

- **Web dashboard bawaan k6**: `K6_WEB_DASHBOARD=true` menampilkan grafik real-time di `http://localhost:5665` selama run, dan `K6_WEB_DASHBOARD_EXPORT=hasil/run1-report.html` menyimpan laporan HTML setelah run selesai.
- `--summary-export=hasil/run1-summary.json` menyimpan ringkasan (avg, p95, p99, dst. sesuai `summaryTrendStats`), dan `--out json=hasil/run1-raw.json` menyimpan raw output. Keduanya dilampirkan di laporan.
- Catat **versi k6** pada laporan.
- Gunakan tag `name` untuk URL berparameter (mis. `GET /children/:child_id/nutrition/today`) agar hasil per endpoint tidak terpecah per ID.
- `http_req_failed` menghitung status 4xx sebagai gagal; atur `http.setResponseCallback` bila ada 4xx yang memang diharapkan.

### 5.2 Test Environment

| Aspek               | Ketentuan                                                                                                                                                                                                                                            |
| :------------------ | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Test server         | **Backend staging yang sudah berjalan di VPS**, `BASE_URL` = `https://stag-api.nusagizi.cloud`. Database dan FastAPI staging sudah terpisah dari produksi, dan OneSignal sudah dikosongkan.                                                          |
| Limit container     | Staging: backend dan PostgreSQL masing-masing `0.8 CPU / 1G` (RAM reservation `256M`). Produksi: backend `0.8 CPU / 256M`. Limit RAM staging **tidak disamakan** dengan produksi; perbedaannya dicatat di laporan dan sebagai limitation (bagian 9). |
| Load generator (k6) | Laptop (Ryzen 5 5600U, 16 GB RAM, sesuai Tabel 4.36 template), **terpisah** dari VPS agar k6 tidak berebut CPU (_CPU contention_) dengan backend. Gunakan kabel LAN atau koneksi yang stabil.                                                        |
| Jaringan            | Traffic melewati internet, sehingga response time sudah termasuk network latency. Catat hasil `ping` ke VPS dan tulis di laporan.                                                                                                                    |

### 5.3 Setup di Staging (VPS)

1. **Pakai staging yang sudah ada.** Tidak perlu membuat stack baru; `BASE_URL` = `https://stag-api.nusagizi.cloud` (tanpa tanda `/` di akhir).
2. **Seed data.** Jalankan `seed-loadtest.sql` pada database staging. Pastikan `auth0_id` pada seed sama dengan `sub` token uji (bagian 4.4). Seed menimpa data staging, jadi backup dulu bila perlu.
3. **Konfigurasi JWT Lokal.** Pasang public key RSA ke `LOADTEST_PUBLIC_KEY_B64` di `.env.staging`, deploy image staging mode load test, recreate `backend-staging`, lalu cek `docker logs` startup berhasil tanpa error validator/JWKS (bagian 4.4).
4. **Pencatatan CPU/RAM (opsional).** Perintah `docker stats` sudah bawaan Docker, bukan tool tambahan. Jalankan di VPS selama run, lalu hentikan dengan `Ctrl+C`:
    ```bash
    while true; do date +%T >> stats-run1.txt; docker stats --no-stream >> stats-run1.txt; sleep 5; done
    ```
    Bila dilewati, kriteria stability (bagian 7.2) hanya memakai metrik k6.
5. **Saat run.** Pastikan tidak ada pengguna lain yang memakai staging. Bila dry run menghasilkan `429`/`403`, whitelist IP laptop pada rate limit atau firewall.

---

## 6. Urutan Pelaksanaan Pengujian

Urutan dari persiapan sampai pelaporan. Tahap A dilakukan sekali, Tahap C diulang 3 kali.

### Tahap A — Persiapan (sekali)

1. Install k6 di laptop, jalankan `k6 version`, dan catat versinya.
2. Siapkan script di folder `load-tests/` (bagian 8) sesuai skenario (bagian 3), model beban (bagian 4), dan threshold (bagian 7.1). Buat folder `hasil/`.
3. Buat pasangan kunci **RSA 2048-bit** (private key di laptop, public key PEM untuk staging).
4. Pasang `LOADTEST_PUBLIC_KEY_B64` di `.env.staging`, deploy & recreate `backend-staging` dengan dukungan public key lokal, lalu cek `docker logs` tanpa error validator/JWKS.
5. Buat **50 token** (40 ibu, 10 pengasuh) dengan kunci privat dan simpan di `data/test-tokens.json` (git-ignored). Masa berlaku 24 jam sehingga cukup untuk seluruh run.
6. Siapkan **seed** `seed-loadtest.sql` (± 1.000 pasangan ibu–anak, 40 di antaranya akun uji, ditambah 10 pengasuh). `auth0_id` pada seed harus sama dengan `sub` token.
7. Cek staging di VPS: database terpisah dari produksi, OneSignal kosong, `AI_SERVICE_BASE_URL` ke FastAPI staging. Jalankan `docker stats --no-stream` untuk mencatat limit container (backend dan PostgreSQL `0.8 CPU / 1G`). Pastikan container PostgreSQL staging tidak dipakai bersama produksi; bila berbagi container, jalankan saat traffic produksi sepi dan catat di laporan.
8. **Backup** database staging bila ada data yang perlu dipertahankan, karena seed akan menimpanya.
9. Cek konektivitas dari laptop: `curl -I https://stag-api.nusagizi.cloud` dan `ping` ke server. Catat latensinya.

### Tahap B — Dry run

1. Restore database staging dari seed, lalu restart container backend dan FastAPI staging.
2. Jalankan dry run (1 VU, satu iteration per skenario):
    ```powershell
    k6 run -e BASE_URL=https://stag-api.nusagizi.cloud -e MODE=dry tests/load.test.js
    ```
3. Periksa: semua `checks` lolos, tidak ada `401`/`403`/`429`/`5xx` (token mock diterima: `GET /user` menghasilkan `200`), S2 tidak ditolak karena duplikasi tanggal, dan S4 `confirm` tidak memanggil R2.
4. Catat **baseline** response time tanpa beban.
5. Bila ada kegagalan, perbaiki (script, seed, token, atau whitelist IP laptop bila `429`/`403`), lalu ulangi dry run.
6. Bila perlu, kalibrasi threshold (bagian 7.1) berdasarkan baseline **pada tahap ini**. Jangan diubah setelah run resmi dimulai.

### Tahap C — Run resmi (ulangi 3 kali: run1, run2, run3)

1. Pastikan tidak ada pengguna lain yang memakai staging dan tidak ada aplikasi berat lain di laptop.
2. Restore database staging dari seed, lalu restart container backend dan FastAPI staging.
3. Pastikan token masih berlaku.
4. (Opsional) Di VPS, mulai pencatatan `docker stats` (bagian 5.3).
5. Dari laptop, jalankan k6 (13 menit) dan pantau di `http://localhost:5665`:
    ```powershell
    # Ganti run1 menjadi run2 dan run3 pada run berikutnya
    $env:K6_WEB_DASHBOARD="true"
    $env:K6_WEB_DASHBOARD_EXPORT="hasil/run1-report.html"
    k6 run -e BASE_URL=https://stag-api.nusagizi.cloud -e DAU=1000 `
      --summary-export=hasil/run1-summary.json `
      --out json=hasil/run1-raw.json `
      tests/load.test.js
    ```
6. Setelah selesai, hentikan `docker stats`, lalu pastikan semua file run tersimpan di `hasil/` (summary, raw JSON, laporan HTML, log stats).
7. Cool-down 5 menit, lalu lanjut ke run berikutnya.

### Tahap D — Pengolahan Hasil

1. Per run, ambil avg, p95, throughput (RPS), error rate, dan `dropped_iterations` per skenario. Idealnya dari fase hold (menit 2–12) dengan memfilter raw JSON berdasarkan waktu. Bila terlalu rumit, pakai summary seluruh run dan catat bahwa fase ramp-up ikut terhitung.
2. Hitung **median** dari tiga run untuk setiap metrik, beserta nilai min dan max.
3. Bandingkan dengan threshold (bagian 7.1) dan tentukan status Lulus/Tidak per skenario.
4. Cek kriteria stability (bagian 7.2): tren p95, `dropped_iterations`, memory/CPU dari `docker stats` terhadap limit (backend 1G: 80% ≈ 800 MB), dan `docker logs`.
5. Bila ada skenario yang Tidak lulus, catat apa adanya dan analisis penyebabnya dengan bagian 2 dan 10. Jangan mengubah threshold agar lulus.

### Tahap E — Pelaporan

1. Isi **Tabel 5.19** pada laporan (subbab 5.2.3): Alat dan beban, Target, Hasil (median), dan Status.
2. Tulis catatan lingkungan di bawah tabel: versi k6, spesifikasi laptop dan VPS, limit container staging (`0.8 CPU / 1G`), latensi `ping`, dan asumsi beban (bagian 4.1).
3. Tulis di **subbab 5.3.4 (Keterbatasan Hasil)**: limit RAM staging 1G, sedangkan produksi 256M (lebih kecil), sehingga hasil memory tidak dapat digeneralisasi ke produksi (bagian 9).
4. Lampirkan file hasil dan, bila ada, log `docker stats`.
5. Setelah selesai: hapus `LOADTEST_PUBLIC_KEY_B64` di `.env.staging`, recreate `backend-staging`, hapus kunci privat dan token, pulihkan data staging dari backup, serta pastikan `test-tokens.json` dan isi `hasil/` tidak ter-commit.

---

## 7. Kriteria Keberhasilan

### 7.1 Threshold k6

Target berikut ditetapkan peneliti sebagai hipotesis awal dan dapat dikalibrasi setelah baseline dari dry run. Nilai akhir dicantumkan pada kolom "Target" Tabel 5.19.

| Metrik                    | Threshold                           | Keterangan                                                                           |
| :------------------------ | :---------------------------------- | :----------------------------------------------------------------------------------- |
| `http_req_failed`         | `rate < 0.01`                       | Kurang dari 1% request gagal.                                                        |
| `checks`                  | `rate > 0.99`                       | Status HTTP dan struktur JSON sesuai kontrak.                                        |
| `dropped_iterations`      | `count == 0`                        | Server mampu mengikuti arrival rate; tidak ada iteration yang terlewat.              |
| S1 Dashboard pertumbuhan  | `avg < 300 ms`, `p(95) < 500 ms`    | Per skenario, memakai tag `scenario`.                                                |
| S2 Simpan pengukuran      | `avg < 300 ms`, `p(95) < 500 ms`    |                                                                                      |
| S3 Menu AI (FastAPI asli) | `p(95) < 3000 ms`, `max < 15000 ms` | Batas atas mengikuti `WriteTimeout 15s`. Nilai `p(95)` dikalibrasi setelah baseline. |
| S4 Foto jurnal            | `avg < 200 ms`, `p(95) < 400 ms`    |                                                                                      |
| L Aktivitas harian        | `p(95) < 500 ms`                    |                                                                                      |

Contoh konfigurasi (_snippet_):

```js
export const options = {
    scenarios: {
        dashboard_pertumbuhan: {
            executor: "ramping-arrival-rate",
            exec: "dashboardPertumbuhan",
            startRate: 0,
            timeUnit: "1m",
            preAllocatedVUs: 20,
            maxVUs: 60,
            stages: [
                { target: 16, duration: "2m" }, // ramp-up
                { target: 16, duration: "10m" }, // hold
                { target: 0, duration: "1m" }, // ramp-down
            ],
        },
        // simpan_pengukuran (4), menu_ai (2), foto_jurnal (2), aktivitas_harian (16)
    },
    thresholds: {
        http_req_failed: ["rate<0.01"],
        checks: ["rate>0.99"],
        dropped_iterations: ["count==0"],
        "http_req_duration{scenario:dashboard_pertumbuhan}": ["avg<300", "p(95)<500"],
        "http_req_duration{scenario:menu_ai}": ["p(95)<3000", "max<15000"],
    },
    summaryTrendStats: ["avg", "min", "med", "max", "p(90)", "p(95)", "p(99)"],
};
```

### 7.2 Kriteria Stability

Diamati pada fase hold 10 menit. Kriteria resource dinyatakan sebagai **persentase terhadap limit container**, bukan angka MB absolut. Limit staging yang dipakai: backend dan PostgreSQL masing-masing `0.8 CPU / 1G`.

| Aspek                                 | Kriteria                                                                                                                        | Sumber Data      |
| :------------------------------------ | :------------------------------------------------------------------------------------------------------------------------------ | :--------------- |
| Response time                         | p95 per menit pada fase hold tidak naik terus-menerus (tidak ada tren degradasi)                                                | Web dashboard k6 |
| Dropped iterations                    | 0                                                                                                                               | k6               |
| Error                                 | Tidak ada timeout atau status 5xx berulang                                                                                      | k6               |
| Log backend                           | Tidak ada timeout `GetUserBySub` (context `5s`) dan tidak ada deadlock pada transaksi `child_nutrition_reports` atau `children` | `docker logs`    |
| Memory backend (opsional)             | Rata-rata < 80% limit (≈ 800 MB dari 1G); tidak ada OOMKill; tren stabil selama fase hold                                       | `docker stats`   |
| CPU backend dan PostgreSQL (opsional) | Rata-rata < 80% limit                                                                                                           | `docker stats`   |

Catatan:

- Angka 80% adalah _rule of thumb_ umum (menyisakan headroom 20%) yang ditetapkan peneliti sebagai hipotesis awal, bukan standar baku.
- CPU% pada `docker stats` relatif terhadap 1 core penuh (100% = 1 core). Dengan limit `0.8 CPU`, nilai maksimumnya ± 80%, sehingga batas 80% dari limit setara ± 64% pada tampilan `docker stats`.
- CPU throttling dan koneksi database tidak diukur langsung; dampaknya hanya terlihat tidak langsung pada response time dan dropped iterations.
- Karena limit RAM staging (1G) lebih besar dari produksi (256M), hasil memory tidak membuktikan backend aman di 256M (bagian 9).

### 7.3 Format Pelaporan (Tabel 5.19 Template)

| Skenario                     | Alat dan beban                                      | Metrik                                | Target       | Hasil            | Status      |
| :--------------------------- | :-------------------------------------------------- | :------------------------------------ | :----------- | :--------------- | :---------- |
| Memuat dashboard pertumbuhan | k6, 16 iterations/min (± 40 concurrent users total) | Rata-rata (avg) dan p95 waktu respons | `[dari 7.1]` | `[median 3 run]` | Lulus/Tidak |
| Menyimpan pengukuran baru    | k6, 4 iterations/min                                | idem                                  | idem         | idem             | idem        |
| Membuat menu AI (FastAPI)    | k6, 2 iterations/min                                | idem                                  | idem         | idem             | idem        |
| Mengunggah foto jurnal       | k6, 2 iterations/min (presign dan confirm saja)     | idem                                  | idem         | idem             | idem        |

Throughput (RPS) dan error rate dilaporkan di bawah tabel sebagai ringkasan keseluruhan.

---

## 8. Struktur File Implementasi (`load-tests/`)

```text
load-tests/
├── README.md                    # Setup dan cara menjalankan k6
├── config/
│   ├── env.js                   # BASE_URL, DAU, tanggal uji, parameter -e
│   └── thresholds.js            # Threshold terpusat per skenario
├── lib/
│   ├── auth.js                  # Rotasi token ibu/pengasuh
│   ├── client.js                # Wrapper http dengan tag `name`
│   └── payloads.js              # Payload valid sesuai DTO backend
├── data/
│   ├── test-data.example.json   # Struktur account pool (token, child_ids, recipe_ids)
│   └── seed-loadtest.sql        # Seeder ± 1.000 ibu–anak dan 10 pengasuh
├── scripts/
│   └── gen-tokens/              # Generator kunci RSA & token RS256 (kunci privat git-ignored)
├── hasil/                       # Output run (summary, raw JSON, laporan HTML), git-ignored
└── tests/
    └── load.test.js             # Lima skenario (S1–S4 dan L); -e MODE=dry untuk dry run
```

---

## 9. Limitations

1. Target load berasal dari asumsi pemakaian (bagian 4.1), bukan dari data produksi.
2. Auth0 dan Cloudflare R2 tidak diuji, sehingga response time skenario S4 hanya mencerminkan sisi backend.
3. Hasil bergantung pada environment dan jaringan saat pengujian, sehingga dilaporkan sebagai median dari tiga run.
4. Hanya load testing yang dilakukan; kapasitas maksimum (breakpoint) dan stability jangka panjang tidak diukur.
5. Penggunaan CPU/RAM hanya diamati kasar lewat `docker stats` (opsional); CPU throttling dan koneksi database tidak diukur langsung.
6. Pengujian dilakukan di staging dengan limit RAM backend **1G**, sedangkan produksi memakai **256M** (lebih kecil). Hasil penggunaan memory tidak dapat digeneralisasi ke produksi; response time dan throughput lebih mewakili karena limit CPU sama (`0.8`).
7. Validasi JWT RS256 tetap dijalankan, namun menggunakan public key RSA lokal (dan `IDTokenVerifier` untuk OTP dilewati saat startup staging) alih-alih mengambil JWKS dari Auth0 asli, sehingga pengambilan JWKS berkala dari Auth0 tidak teruji (dampak kecil karena JWKS di-cache).

---

## 10. Optimasi yang Dapat Dipertimbangkan Setelah Hasil Keluar (Bila Ada Bottleneck)

- Memverifikasi query `GET /dashboard/children` dengan `EXPLAIN ANALYZE` sebelum menambah index.
- Menetapkan `MaxConns`/`MinConns` pada `pgxpool.Config`.
- Menambah composite index `(child_id, created_at DESC)` atau `(child_id, measured_at DESC)` pada tabel anak yang dipakai `LEFT JOIN LATERAL`.
- In-memory cache dengan TTL singkat (30–60 detik) untuk `GetUserBySub`.
- Menyelaraskan `WriteTimeout` dengan timeout client FastAPI, atau memindahkan pembuatan menu menjadi proses asinkron (_async job_).
- Memperbaiki parameter `:child_id` pada `UpdateGrowthReport` dan `DeleteGrowthReport`.

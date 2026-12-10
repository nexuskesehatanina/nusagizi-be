# Panduan Operasional Pelaksanaan Load Test (`nusagizi_be`)

Dokumen ini adalah panduan operasional langkah demi langkah untuk menjalankan _load testing_ menggunakan **Grafana k6** dan **JWT RS256 dengan Public Key Lokal** mengacu pada [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md).

> **Ringkasan Scope:** Hanya _load testing_ (tanpa stress, spike, atau soak testing) terhadap backend staging (`https://stag-api.nusagizi.cloud`) + FastAPI staging, menggunakan 5 skenario (`S1`–`S4` dan `L`) pada `DAU=1000` (40 session/menit, ± 40 concurrent users, total durasi 13 menit per run).

---

## Prasyarat Teknis pada Codebase (`nusagizi_be`)

Untuk menyederhanakan pengujian tanpa membuat akun dummy di Auth0 maupun menyiapkan Mock JWKS Server HTTPS, codebase menggunakan mekanisme **opt-in** via env `LOADTEST_PUBLIC_KEY_B64` (hanya aktif bila `APP_ENV=staging`, default mati jika kosong, dan diblokir di `production`):

1. **`internal/auth/validator.go`**: Saat `APP_ENV=staging` dan env `LOADTEST_PUBLIC_KEY_B64` diisi, `validator.WithKeyFunc(...)` membaca public key RSA lokal dari env tersebut (validasi signature RS256, `iss`, `aud`, `exp`, dan `GetUserBySub` tetap berjalan penuh).
2. **`cmd/api/main.go`**: Saat mode load test aktif, pemanggilan `auth0client.NewIDTokenVerifier(...)` dilewati agar startup tidak `log.Fatal` mengambil JWKS Auth0 (hanya dipakai oleh `POST /confirm-email` yang _Out of Scope_).

- Auth0 (login, `POST /confirm-email`, `POST /onboarding`), Cloudflare R2 (upload biner), OneSignal, serta endpoint destruktif/bermasalah (`PATCH`/`DELETE /growth-reports/:child_growth_report_id`) berada di luar scope.

---

## Tahap A — Persiapan (Dilakukan Sekali)

### 1. Siapkan k6 dan Struktur `load-tests/` di Laptop

- Install Grafana k6 di laptop (terpisah dari VPS agar tidak terjadi _CPU contention_). Gunakan kabel LAN atau koneksi internet yang stabil.
- Cek dan catat versi k6 untuk laporan:
  ```powershell
  k6 version
  ```
- Pastikan script di `load-tests/` sudah lengkap sesuai Bagian 8 [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md) dan folder `load-tests/hasil/` tersedia.
- Generator kunci & token tersedia di [scripts/gen-tokens/main.go](./scripts/gen-tokens/main.go).

### 2. Buat Pasangan Kunci RSA & 50 Token RS256

Jalankan generator dari root repository (`nusagizi_be`) dengan mengisi `AUTH0_DOMAIN` dan `AUTH0_AUDIENCE` milik staging:

```powershell
go run ./load-tests/scripts/gen-tokens -domain <AUTH0_DOMAIN_STAGING> -audience <AUTH0_AUDIENCE_STAGING>
```

Perintah tersebut otomatis membuat/memakai ulang private key di `load-tests/data/loadtest-private.pem` (**git-ignored**), menyimpan public key Base64 1-baris di `load-tests/data/loadtest-public.b64`, mencetak baris `LOADTEST_PUBLIC_KEY_B64=...` untuk `.env.staging`, dan menghasilkan 50 token di `load-tests/data/test-tokens.json`.

### 3. Konfigurasi & Verifikasi Staging di VPS

1. Di `.env.staging` VPS:
    - Tambahkan `LOADTEST_PUBLIC_KEY_B64` berisi public key RSA (format Base64 1-baris) dari langkah A.2.
    - Catat nilai `AUTH0_DOMAIN` dan `AUTH0_AUDIENCE` staging (harus sama persis dengan klaim `iss` dan `aud` pada token uji).
    - Pastikan OneSignal dinonaktifkan: `ONESIGNAL_APP_ID=""` dan `ONESIGNAL_REST_API_KEY=""`.
    - Pastikan `AI_SERVICE_BASE_URL` mengarah ke instance FastAPI staging (bukan produksi).
2. Pastikan image `backend-staging` yang terpasang sudah mendukung `LOADTEST_PUBLIC_KEY_B64`, lalu recreate container:
    ```bash
    docker compose -f docker-compose.base-staging.yml -f docker-compose.staging.yml up -d --force-recreate --no-deps backend-staging
    ```
3. Cek log startup dan pastikan tidak ada error `gagal memuat JWKS Auth0`:
    ```bash
    docker logs nusagizi-backend-staging
    ```
4. Verifikasi isolasi & resource container staging:
    - Pastikan database staging (`nusagizi_staging`) terpisah dari produksi (`nusagizi_prod`).
    - Pastikan container PostgreSQL staging tidak dipakai bersama produksi; bila berbagi container, rencanakan eksekusi saat traffic produksi sepi dan catat di laporan.
    - Jalankan `docker stats --no-stream` untuk mencatat limit container staging (backend dan PostgreSQL `0.8 CPU / 1G`, RAM reservation `256M`; berbeda dengan produksi `0.8 CPU / 256M`).

### 4. Verifikasi Token RS256 (`load-tests/data/test-tokens.json`)

File `load-tests/data/test-tokens.json` (git-ignored) yang dihasilkan pada langkah A.2 mengikuti struktur [data/test-data.example.json](./data/test-data.example.json) untuk **40 ibu + 10 pengasuh** dengan klaim:

- **Header:** `alg: "RS256"`, `typ: "JWT"`, `kid: "loadtest-key-1"`
- **Payload Claims:**
    - `iss`: `"https://<AUTH0_DOMAIN>/"` (diakhiri `/`)
    - `aud`: sama dengan `AUTH0_AUDIENCE` staging
    - `sub`: `"auth0|loadtest-mother-01"` s/d `"40"` dan `"auth0|loadtest-caregiver-01"` s/d `"10"`
    - `iat`: **± 5 menit ke belakang** (untuk menghindari selisih jam antara laptop dan VPS)
    - `exp`: waktu sekarang + **24 jam** (cukup untuk dry run hingga seluruh run resmi)
    - `https://api.nusagizi.com/email` dan `https://api.nusagizi.com/username`: **sama persis dengan data seed** pada [data/seed-loadtest.sql](./data/seed-loadtest.sql) (mis. `loadtest.mother.0001@nusagizi.test` dan `loadtest.caregiver.01@nusagizi.test`)

Simpan hasilnya ke `load-tests/data/test-tokens.json` (git-ignored) mengikuti struktur [data/test-data.example.json](./data/test-data.example.json). _(Jika masa berlaku 24 jam habis sebelum run berikutnya, jalankan ulang perintah `go run ./load-tests/scripts/gen-tokens ...` — private key lama otomatis dipakai ulang sehingga `LOADTEST_PUBLIC_KEY_B64` di VPS tidak perlu diubah.)_

### 5. Backup & Seed Database Staging

1. **Backup database staging** terlebih dahulu apabila ada data yang perlu dipertahankan, karena proses seed akan menimpa/mengisi ulang data staging.
2. Pastikan Anda terhubung ke database staging (`nusagizi_staging`, **bukan** `nusagizi_prod`).
3. Jalankan [data/seed-loadtest.sql](./data/seed-loadtest.sql) (± 1.000 pasangan ibu–anak, 40 di antaranya akun uji ibu, ditambah 10 akun pengasuh dan menu 7 hari yang mencakup tanggal run).
4. Pastikan kolom `auth0_id`, `email`, dan `username` pada seed selaras dengan klaim token agar tidak bentrok constraint unique maupun gagal saat lazy provisioning/lookup.

### 6. Cek Konektivitas dari Laptop

Jalankan dari laptop dan catat latensi jaringan untuk laporan:

```powershell
curl -I https://stag-api.nusagizi.cloud
ping stag-api.nusagizi.cloud
```

---

## Tahap B — Dry Run (`1 VU`, 1 Iteration per Skenario)

1. Restore database staging dari seed, lalu restart container `backend-staging` dan FastAPI staging.
2. Dari folder `load-tests/`, jalankan dry run:
    ```powershell
    cd load-tests
    k6 run -e BASE_URL=https://stag-api.nusagizi.cloud -e MODE=dry tests/load.test.js
    ```
3. Verifikasi seluruh hal berikut:
    - Semua `checks` lolos (`> 99%`).
    - Tidak ada status `401`, `403`, `429`, atau `5xx` (token mock diterima dan `GET /user` menghasilkan `200`). Bila muncul `429`/`403`, whitelist IP laptop pada rate limit atau firewall.
    - S2 (`POST /children/:child_id/growth-reports`) tidak ditolak karena duplikasi tanggal pengukuran.
    - S4 (`POST /images/confirm`) tidak melakukan network call ke Cloudflare R2 (bila ya, keluarkan dari skenario dan catat).
4. Catat **baseline** response time tanpa beban.
5. Bila ada kegagalan, perbaiki (script, seed, token, atau whitelist IP) lalu ulangi dry run.
6. Bila perlu, kalibrasi threshold (Bagian 7.1 [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md)) berdasarkan baseline **pada tahap ini**. Jangan ubah threshold setelah run resmi dimulai.

---

## Tahap C — Run Resmi (Ulangi 3 Kali: `run1`, `run2`, `run3`)

Lakukan langkah 1–7 berikut untuk setiap run (`run1`, lalu `run2`, lalu `run3`):

1. Pastikan tidak ada pengguna lain yang memakai staging dan tutup aplikasi berat di laptop.
2. **Restore database staging dari seed**, lalu restart container `backend-staging` dan FastAPI staging.
3. Pastikan token di `load-tests/data/test-tokens.json` masih berlaku.
4. _(Opsional)_ Di VPS, mulai pencatatan resource container:
    ```bash
    # Ganti stats-run1.txt menjadi stats-run2.txt / stats-run3.txt
    while true; do date +%T >> stats-run1.txt; docker stats --no-stream >> stats-run1.txt; sleep 5; done
    ```
5. Dari laptop (di dalam folder `load-tests/`), jalankan k6 berdurasi **13 menit** (2m ramp-up, 10m hold, 1m ramp-down) dan pantau dashboard real-time di `http://localhost:5665`:
    ```powershell
    # Ganti run1 menjadi run2 dan run3 pada run berikutnya
    $env:K6_WEB_DASHBOARD="true"
    $env:K6_WEB_DASHBOARD_EXPORT="hasil/run1-report.html"
    k6 run -e BASE_URL=https://stag-api.nusagizi.cloud -e DAU=1000 `
      --summary-export=hasil/run1-summary.json `
      --out json=hasil/run1-raw.json `
      tests/load.test.js
    ```
6. Setelah run selesai, hentikan pencatatan `docker stats` di VPS (`Ctrl+C`) dan pastikan semua artefak run tersimpan di `load-tests/hasil/` (`*-summary.json`, `*-raw.json`, `*-report.html`) serta file log stats.
7. Tunggu **cool-down 5 menit**, lalu ulangi dari langkah 1 untuk `run2` dan `run3`.

---

## Tahap D — Pengolahan Hasil & Evaluasi Stability

1. Untuk setiap run (`run1`, `run2`, `run3`), ambil **avg**, **p95**, **throughput (RPS)**, **error rate**, dan **`dropped_iterations`** per skenario (`S1`–`S4` dan `L`).
    - Idealnya ambil dari fase **hold** (menit 2–12) dengan memfilter raw JSON (`hasil/run*-raw.json`) berdasarkan waktu. Bila memakai summary seluruh run, catat di laporan bahwa fase ramp-up ikut terhitung.
2. Hitung **median**, **min**, dan **max** dari ketiga run untuk setiap metrik.
3. Bandingkan nilai median dengan threshold pada Bagian 7.1 [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md) untuk menentukan status **Lulus/Tidak** per skenario (jangan mengubah threshold agar lulus).
4. Periksa kriteria **stability** (Bagian 7.2 [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md)):
    - Tren p95 per menit pada fase hold di web dashboard k6 tidak naik terus-menerus.
    - `dropped_iterations == 0` dan tidak ada timeout/`5xx` berulang.
    - `docker logs nusagizi-backend-staging` bebas dari timeout `GetUserBySub` (context `5s`) dan deadlock pada transaksi `child_nutrition_reports` atau `children`.
    - _(Jika mencatat `docker stats`)_ Rata-rata memory backend `< 80%` limit (`≈ 800 MB` dari `1G`) tanpa OOMKill dengan tren stabil pada fase hold, serta rata-rata CPU backend & PostgreSQL `< 80%` limit (`± 64%` pada tampilan `docker stats` untuk limit `0.8 CPU`).
5. Bila ada skenario yang tidak lulus, catat apa adanya dan analisis penyebabnya mengacu pada Bagian 2 dan Bagian 10 [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md).

---

## Tahap E — Pelaporan & Pembersihan Pasca-Pengujian

1. **Isi Tabel 5.19** laporan (subbab 5.2.3): Alat dan beban, Target, Hasil (median 3 run), Status, serta ringkasan throughput (RPS) dan error rate di bawah tabel.
2. **Tulis catatan lingkungan** di bawah tabel: versi k6, spesifikasi laptop & VPS, limit container staging (`0.8 CPU / 1G`), latensi `ping`, dan asumsi beban (DAU `1.000`, peak `20%`, ± 40 concurrent users).
3. **Tulis keterbatasan hasil** pada subbab 5.3.4 mengacu Bagian 9 [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md) (khususnya limit RAM staging `1G` vs produksi `256M`, sehingga hasil memory tidak dapat digeneralisasi ke produksi).
4. **Lampirkan** file hasil (`*-summary.json`, `*-raw.json`, `*-report.html`) dan log `docker stats` (bila ada).
5. **Cleanup staging & lokal:**
    - Hapus `LOADTEST_PUBLIC_KEY_B64` dari `.env.staging`.
    - Recreate container `backend-staging` (`make staging-up`), lalu cek `docker logs` untuk memastikan koneksi ke Auth0 kembali normal (tidak perlu `git revert` maupun rebuild image).
    - Hapus kunci privat RSA dan `load-tests/data/test-tokens.json`.
    - Pulihkan database staging dari backup sebelum pengujian.
    - Pastikan `load-tests/data/test-tokens.json` dan isi `load-tests/hasil/` (selain `.gitkeep`) tidak ikut ter-commit ke Git.

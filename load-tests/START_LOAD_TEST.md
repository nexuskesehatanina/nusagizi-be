# Panduan Lengkap Pelaksanaan Load Test dengan Mock JWKS Server (`nusagizi_be`)

Dokumen ini berisi langkah-langkah operasional dari awal hingga akhir untuk menjalankan _load test_ menggunakan **Mock JWKS Server** (tanpa membuat akun dummy di Auth0) mengacu pada [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md).

---

## Prasyarat Teknis pada Codebase (`nusagizi_be`)

Saat backend startup, ada **dua tempat** yang mengambil JWKS melalui **`https://` (hardcoded)**:

1. `internal/auth/validator.go` -> mengakses `https://<AUTH0_DOMAIN>/.well-known/openid-configuration`, lalu `jwks_uri` di dalamnya.
2. `internal/auth/auth0client/jwks_verifier.go` (dipanggil di `cmd/api/main.go` saat startup) -> mengakses `https://<AUTH0_DOMAIN>/.well-known/jwks.json`. Jika gagal, backend akan `log.Fatal`.

Karena itu, pilih salah satu dari 2 cara berikut untuk menjalankan Mock JWKS di staging:

- **Opsi 1 (Tanpa ubah kode Go sama sekali):** Jalankan Mock JWKS di balik HTTPS yang valid — misalnya lewat reverse proxy (Caddy/Nginx) dengan subdomain staging seperti `mock-auth.nusagizi.cloud` (SSL Let's Encrypt), atau self-signed CA yang di-install ke trust store container `backend-staging`.
- **Opsi 2 (Ubah konfigurasi non-prod):** Izinkan `AUTH0_JWKS_BASE_URL` memakai `http://mock-jwks:9098` di jaringan internal Docker staging sehingga tidak perlu domain publik atau sertifikat TLS.

---

## Step 1 — Buat Pasangan Kunci RSA (Private & Public Key)

Buat 1 pasang kunci **RSA 2048-bit** (lewat `openssl` atau script Go/Node):

- **Public key** diformat menjadi JSON **JWKS** (`kty: "RSA"`, `alg: "RS256"`, `use: "sig"`, `kid: "loadtest-key-1"`, `n`, `e`).
- **Private key** disimpan lokal di laptop untuk menandatangani token JWT uji.

---

## Step 2 — Jalankan Mock JWKS Server

Jalankan server HTTP ringan (bisa sebagai service tambahan sementara di Docker staging atau standalone Go/Node) yang melayani **2 endpoint GET statis**:

1. `GET /.well-known/openid-configuration`
    ```json
    {
        "issuer": "https://<AUTH0_DOMAIN>/",
        "jwks_uri": "https://<AUTH0_DOMAIN>/.well-known/jwks.json"
    }
    ```
2. `GET /.well-known/jwks.json`
    ```json
    {
        "keys": [
            {
                "kty": "RSA",
                "use": "sig",
                "alg": "RS256",
                "kid": "loadtest-key-1",
                "n": "<modulus_base64url>",
                "e": "AQAB"
            }
        ]
    }
    ```
    _(Pastikan nilai `issuer` diakhiri tanda `/` persis seperti format Auth0.)_

---

## Step 3 — Arahkan `backend-staging` ke Mock JWKS Server

Di `.env.staging` VPS:

- Ubah `AUTH0_DOMAIN` ke domain Mock JWKS Anda (mis. `mock-auth.nusagizi.cloud` untuk Opsi 1).
- Pastikan `AUTH0_AUDIENCE=https://staging.api.nusagizi.com` (harus sama dengan klaim `aud` saat mencetak token).
- Kosongkan `ONESIGNAL_APP_ID=""` dan `ONESIGNAL_REST_API_KEY=""`.
- Pastikan `AI_SERVICE_BASE_URL` mengarah ke FastAPI staging.
- Restart container `backend-staging`:
    ```bash
    docker compose -f docker-compose.base-staging.yml -f docker-compose.staging.yml up -d --force-recreate --no-deps backend-staging
    ```
- Cek `docker logs nusagizi-backend-staging` untuk memastikan startup berhasil tanpa error `gagal memuat JWKS Auth0`.

_(Endpoint `POST /confirm-email` dan `POST /onboarding` termasuk Out of Scope, sehingga Auth0 M2M Management API tidak pernah dipanggil selama load test.)_

---

## Step 4 — Seed Database Staging (`nusagizi_staging`)

- Pastikan Anda terhubung ke database **`nusagizi_staging`** (**bukan** `nusagizi_prod`, karena keduanya berbagi satu container PostgreSQL).
- Jalankan [data/seed-loadtest.sql](./data/seed-loadtest.sql) pada `nusagizi_staging` (mengisi 1.000 pasangan ibu–anak + 10 pengasuh).
- **Tidak perlu** mengubah kolom `auth0_id` di database, karena `sub` pada token akan dicetak sama persis dengan seed (`auth0|loadtest-mother-01..40` dan `auth0|loadtest-caregiver-01..10`).

---

## Step 5 — Generate `load-tests/data/test-tokens.json` Secara Lokal

Jalankan script generator token lokal menggunakan **Private Key** dari Step 1 untuk menandatangani **40 token ibu + 10 token pengasuh** berformat **RS256**, dengan struktur:

- **Header:** `alg: "RS256"`, `typ: "JWT"`, `kid: "loadtest-key-1"`
- **Payload Claims:**
    - `iss`: `"https://<AUTH0_DOMAIN>/"`
    - `aud`: `"https://staging.api.nusagizi.com"`
    - `sub`: `"auth0|loadtest-mother-01"` s/d `"40"` dan `"auth0|loadtest-caregiver-01"` s/d `"10"`
    - `iat`: timestamp saat ini
    - `exp`: waktu sekarang + 24 jam (aman dari _expired_ di tengah pengujian)
    - `https://api.nusagizi.com/email` & `https://api.nusagizi.com/username`

Simpan hasilnya ke `load-tests/data/test-tokens.json` mengikuti format [data/test-data.example.json](./data/test-data.example.json).

---

## Step 6 — Verifikasi, Dry Run, & Run Resmi k6

1. **Cek prasyarat dari laptop (terpisah dari VPS):**

    ```powershell
    k6 version
    curl -I https://stag-api.nusagizi.cloud
    ping stag-api.nusagizi.cloud
    ```

    _(Catat versi k6 dan latensi `ping` untuk laporan.)_

2. **Jalankan Dry Run (`1 VU`, 1 iterasi per skenario):**

    ```powershell
    cd load-tests
    k6 run -e BASE_URL=https://stag-api.nusagizi.cloud -e MODE=dry tests/load.test.js
    ```

    Pastikan seluruh `checks` lolos (`> 99%`) dan tidak ada `401`/`403`/`429`/`5xx`.

3. **Run Resmi (ulangi 3 kali: `run1`, `run2`, `run3`):**
   Sebelum setiap run, restore `nusagizi_staging` ke kondisi seed bersih dan restart container `backend-staging` serta FastAPI staging.
   _(Opsional)_ Di VPS, mulai pencatatan `docker stats`:
    ```bash
    while true; do date +%T >> stats-run1.txt; docker stats --no-stream >> stats-run1.txt; sleep 5; done
    ```
    Dari laptop (folder `load-tests/`), jalankan load test 13 menit dan pantau di `http://localhost:5665`:
    ```powershell
    $env:K6_WEB_DASHBOARD="true"
    $env:K6_WEB_DASHBOARD_EXPORT="hasil/run1-report.html"
    k6 run -e BASE_URL=https://stag-api.nusagizi.cloud -e DAU=1000 `
      --summary-export=hasil/run1-summary.json `
      --out json=hasil/run1-raw.json `
      tests/load.test.js
    ```
    Setelah selesai, hentikan `docker stats`, tunggu _cool-down_ 5 menit, lalu ulangi untuk `run2` dan `run3`.

---

## Step 7 — Pengolahan Hasil & Kembalikan Konfigurasi Staging

1. Hitung **median** (serta min dan max) dari `run1`, `run2`, dan `run3` untuk mengisi Tabel 5.19 sesuai Bagian 6 (Tahap D & E) pada [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md).
2. Setelah seluruh pengujian selesai, kembalikan `AUTH0_DOMAIN` & `AUTH0_AUDIENCE` di `.env.staging` ke konfigurasi tenant Auth0 normal, restart `backend-staging`, dan matikan Mock JWKS Server.
3. Pastikan `load-tests/data/test-tokens.json` serta isi `load-tests/hasil/` tidak ikut ter-commit ke Git.

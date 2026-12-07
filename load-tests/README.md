# Panduan Menjalankan Load Test k6 — NusaGizi Backend

Implementasi script *load testing* di folder ini mengikuti [RANCANGAN_LOAD_TEST.md](./RANCANGAN_LOAD_TEST.md) (hanya *load testing* dengan **web dashboard bawaan k6** terhadap server staging VPS `https://stag-api.nusagizi.cloud`).

## 1. Struktur Folder

```text
load-tests/
├── README.md
├── RANCANGAN_LOAD_TEST.md
├── config/
│   ├── env.js                   # BASE_URL, DAU, MODE, tanggal uji (WIB)
│   └── thresholds.js            # Threshold SLO per skenario (Bagian 7.1)
├── lib/
│   ├── auth.js                  # Rotasi token ibu/pengasuh (iterationInTest % users.length)
│   ├── client.js                # Wrapper http dengan tag `name` & thinkTime 1-3s
│   └── payloads.js              # Payload JSON valid sesuai DTO backend
├── data/
│   ├── test-data.example.json   # Template struktur token pool
│   └── seed-loadtest.sql        # Seeder 1.000 ibu-anak & 10 pengasuh
├── hasil/                       # Output summary JSON, raw JSON, dan laporan HTML
└── tests/
    └── load.test.js             # 5 skenario (S1-S4 & L) + dukungan -e MODE=dry
```

## 2. Tahap Persiapan

1. **Cek versi k6** (catat versinya di laporan):
   ```powershell
   k6 version
   ```
2. **Backup & Seed Database Staging:**
   Jalankan [data/seed-loadtest.sql](./data/seed-loadtest.sql) pada database staging. Script akan mengisi ± 1.000 pasangan ibu–anak (40 akun uji pertama `auth0|loadtest-mother-01..40` + 960 data volume latar belakang) dan 10 akun pengasuh (`auth0|loadtest-caregiver-01..10`).
   > Pastikan kolom `auth0_id` pada 40 akun ibu & 10 pengasuh di database sama dengan `sub` pada akun Auth0 uji Anda.
3. **Siapkan Token Auth0 Uji:**
   Salin template menjadi `load-tests/data/test-tokens.json` (file ini di-ignore oleh `.gitignore`):
   ```powershell
   Copy-Item load-tests\data\test-data.example.json load-tests\data\test-tokens.json
   ```
   Isi token JWT RS256 yang valid (masa berlaku ≥ 20 menit) untuk 40 akun ibu dan 10 akun pengasuh di `load-tests/data/test-tokens.json`.

## 3. Tahap Dry Run (1 VU, 1 Iteration per Skenario)

Pastikan seluruh endpoint, token, tanggal pengukuran, dan `checks` lolos sebelum run resmi:

```powershell
cd load-tests
k6 run -e BASE_URL=https://stag-api.nusagizi.cloud -e MODE=dry tests/load.test.js
```

## 4. Tahap Run Resmi (13 Menit — Ulangi 3 Kali: `run1`, `run2`, `run3`)

Restore database staging dari seed & restart container backend/FastAPI sebelum setiap run, lalu jalankan dari folder `load-tests/`:

```powershell
$env:K6_WEB_DASHBOARD="true"
$env:K6_WEB_DASHBOARD_EXPORT="hasil/run1-report.html"
k6 run -e BASE_URL=https://stag-api.nusagizi.cloud -e DAU=1000 `
  --summary-export=hasil/run1-summary.json `
  --out json=hasil/run1-raw.json `
  tests/load.test.js
```

Selama pengujian berjalan, buka web dashboard bawaan k6 di `http://localhost:5665`. Setelah selesai, ganti `run1` menjadi `run2` dan `run3` (dengan jeda *cool-down* 5 menit antar run).

### Parameter Override Opsional (`-e`)
- `BASE_URL`: default `https://stag-api.nusagizi.cloud`
- `DAU`: default `1000` (menskalakan arrival rate S1–S4 dan L secara proporsional)
- `MODE`: `load` (default, 13 menit `ramping-arrival-rate`) atau `dry` (`1 VU`, `1 iteration` per skenario)
- `TEST_DATA_PATH`: default `../data/test-tokens.json`
- `DEBUG_ERRORS`: `true` untuk mencetak detail HTTP status non-expected ke console

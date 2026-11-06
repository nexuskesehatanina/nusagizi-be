# Implementation Plan — Reminder Cron Closed-Loop

Status: Rencana implementasi; belum ada perubahan kode aplikasi atau pengujian runtime.

## 1. Tujuan

Menyelesaikan tiga reminder pada [arsitektur bagian 3c](file:///f:/Project/ProjectLomba/nusagizi_be/markdown/notification/notification_arch.md#L135-L143) dengan mekanisme [Case 5](file:///f:/Project/ProjectLomba/nusagizi_be/markdown/notification/notification_arch.md#L542-L586):

Cron → Go mengevaluasi PostgreSQL → OneSignal → Flutter → pengguna mengisi data → PostgreSQL berubah → evaluasi berikutnya tidak mengingatkan aksi yang selesai.

| Job                | Jadwal Asia/Jakarta | Eligibility                             |
| ------------------ | ------------------- | --------------------------------------- |
| `remind_no_photo`  | `0 20 * * *`        | Belum ada foto makan hari ini           |
| `remind_no_growth` | `0 9 25 * *`        | Belum ada laporan pertumbuhan bulan ini |
| `remind_no_kpsp`   | `0 9 * * 1`         | Anak jatuh tempo screening KPSP         |

Generator menu/AI tidak dibangun ulang. Implementasi Flutter merupakan dependensi lintas repository.

## 2. Temuan kode saat ini

- [scheduler.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go) sudah mendaftarkan ketiga reminder dengan timezone Jakarta, timeout job 10 menit, recovery panic, dan lifecycle start/stop.
- [notification_repository.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go) sudah memiliki query kandidat foto/growth/KPSP. Query mengambil ibu melalui profil ibu dan anak aktif, belum menyertakan caregiver meski sebagian komentar menyebut caregiver.
- [notification_service.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go) sudah tersedia; detail persistensi dan payload reminder perlu audit lanjutan.
- [onesignal.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/pusher/onesignal.go) sudah menggunakan external ID, payload `type` dan extra data, batch 2.000 penerima, timeout HTTP, dan retry SDK. Kredensial kosong saat ini mengembalikan nil tanpa pengiriman.
- [main.go](file:///f:/Project/ProjectLomba/nusagizi_be/cmd/api/main.go) sudah menghubungkan notification service dengan scheduler dan menjalankannya.

**Implikasi:** pekerjaan berupa audit, penyelesaian, dan hardening existing flow, bukan menambah registration cron duplikat.

Catatan dan keputusan untuk tahap awal development:

1. **Arti “sudah upload foto”:**
    - **Semua entri `child_photos` dihitung valid:** Seluruh record yang tercatat pada tabel `child_photos` milik masing-masing anak dianggap sah sebagai bukti foto hari ini, terlepas dari apakah `is_review_required` bernilai `true` maupun `false`. Query tidak membutuhkan filter status atau kategori tambahan.
    - **Penyimpanan UTC & evaluasi hari berjalan:** Di database, kolom timestamp (`created_at`) disimpan dalam format UTC. Saat cron pengingat berjalan pada pukul 20:00 WIB, query memeriksa apakah anak memiliki foto pada hari kalender yang sedang dialami pengguna (00:00 - 23:59 WIB). Pencocokan ini dilakukan di query dengan mengonversi timestamp UTC ke tanggal kalender hari tersebut (misalnya `(cp.created_at AT TIME ZONE 'Asia/Jakarta')::date = (now() AT TIME ZONE 'Asia/Jakarta')::date` atau rentang batas waktu UTC yang setara).
    - **Evaluasi per masing-masing anak:** Pengecekan dievaluasi per anak aktif. Jika Budi sudah memiliki foto makan hari ini, Budi tidak diingatkan; jika adiknya (Siti) belum ada foto hari ini, ibu tetap akan menerima reminder untuk Siti. Foto dari hari-hari sebelumnya tidak berlaku untuk hari ini.

2. **Pertumbuhan memakai tanggal pengukuran dan mengecualikan laporan yang dihapus.** Keputusan: tetap gunakan `measured_at`, bukan waktu input. Jadi data yang dimasukkan pada Oktober tetapi memiliki `measured_at` September tetap dihitung sebagai laporan September. Laporan yang sudah dihapus secara soft-delete tidak dihitung.
    - Berdasarkan [migrasi](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L189-L200), `measured_at` bertipe `DATE NOT NULL`. Tipe `DATE` hanya menyimpan tanggal kalender, misalnya `2026-10-01`; tidak menyimpan jam, offset UTC, atau timezone.
    - Karena itu, perhitungan “bulan pengukuran” tidak memerlukan konversi UTC maupun `Asia/Jakarta`. Nilai `2026-10-01` selalu termasuk Oktober terlepas dari timezone sesi database atau aplikasi.
    - Query cukup menggunakan batas tanggal setengah terbuka: `measured_at >= tanggal_awal_bulan` dan `measured_at < tanggal_awal_bulan_berikutnya`. Tanggal batas bulan tersebut dapat dihitung oleh aplikasi berdasarkan bulan yang sedang dievaluasi oleh cron.
    - Catatan skema: migrasi yang tersedia belum mendefinisikan kolom `deleted_at` pada `child_growth_reports`. Agar laporan soft-delete benar-benar dapat dikecualikan, implementasi perlu memakai kolom/status penghapusan yang memang tersedia pada skema database aktual; jika belum ada, kebutuhan soft-delete memerlukan perubahan skema terlebih dahulu.

3. **KPSP menggunakan `next_check_date`, bukan interval tiga bulan tetap.** Ya, [kolom jadwal pemeriksaan berikutnya](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000004_create_core_domain_tables.up.sql#L209-L217) dapat menjadi acuan, selama nilainya dihitung dan diperbarui dengan benar oleh alur screening. Ambil jadwal dari **laporan screening valid terbaru per anak**, bukan sembarang laporan lama; jadwal lama yang lewat tidak boleh memicu reminder jika anak sudah screening lagi. Sesuai kata “sudah terlewat”, gunakan `next_check_date < tanggal_hari_ini`; jika ingin mengingatkan tepat pada tanggal jatuh tempo juga, gunakan `<=` setelah dikonfirmasi. Karena bertipe `DATE`, perbandingan memakai tanggal kalender yang ditetapkan secara eksplisit, bukan jam instant; timezone untuk menentukan “hari ini” masih perlu disepakati. Anak yang belum pernah screening atau memiliki nilai `NULL` tidak dapat ditentukan due hanya dari kolom ini: untuk aturan minimal ini tidak dikirim otomatis, dan kebijakan screening pertama perlu ditetapkan terpisah. Evaluasi tetap pada cron Senin, bukan langsung saat tanggal terlewati.

4. **Notification dibuat per anak dan menyertakan nama anak.** Query perlu menghasilkan penerima dan nama anak yang belum memenuhi kondisi. Contoh: “Budi belum memiliki laporan tumbuh kembang bulan ini” dan “Siti belum memiliki laporan tumbuh kembang bulan ini” adalah dua reminder yang memang diinginkan. Nama digunakan untuk isi notification; deep link spesifik anak tidak diperlukan untuk kebutuhan ini. ID anak boleh tetap dipakai internal agar dua anak bernama sama tidak tertukar, tetapi tidak perlu ditambahkan ke payload Flutter hanya untuk menampilkan nama.

5. **Batasi kompleksitas pengiriman sesuai deployment saat ini.** Reminder sejenis untuk dua anak berbeda **bukan duplikasi**. Duplikasi sebenarnya adalah reminder untuk penerima, anak, tipe, dan periode yang sama terkirim ulang tanpa disengaja. Saat ini backend satu container, tidak ada pencatatan status delivery di database, dan tidak ada fitur mematikan reminder tertentu. Karena itu ledger/outbox, tracking delivery, preferensi reminder, dan koordinasi multi-replica **tidak dijadikan syarat tahap awal ini**. Cukup pastikan query tidak menggandakan pasangan penerima–anak dan setiap job terdaftar satu kali. Satu container mengurangi risiko, tetapi tidak menjamin bebas pengiriman ulang akibat pemanggilan manual, overlap, atau retry provider; risiko residual ini diterima dulu, bukan dijanjikan exactly-once.

6. **Catch-up jadwal terlewat ditunda.** Untuk development awal dengan satu container, keputusan ini masuk akal selama reminder bukan layanan dengan kewajiban waktu yang ketat. Jika aplikasi mati saat jadwal tiba, job dilewati dan menunggu jadwal berikutnya: foto besok, KPSP Senin berikutnya, growth tanggal 25 bulan berikutnya. Jadi catch-up bukan kebutuhan wajib sekarang, tetapi konsekuensinya perlu diketahui dan dapat ditinjau kembali ketika masuk produksi. Tidak perlu menambah mekanisme catch-up pada tahap ini.

## 3. Kontrak usulan — menunggu konfirmasi

- Evaluasi per anak aktif; bila anak A selesai tetapi B belum, wali masih eligible untuk B.
- Reminder dikirim **per anak**, bukan diagregasi per pengguna. Dua reminder untuk anak yang berbeda dalam satu keluarga (misalnya "Budi belum upload foto" dan "Siti belum upload foto") adalah perilaku yang diinginkan, bukan duplikasi. Duplikasi yang harus dicegah adalah reminder untuk **penerima + anak + tipe + periode yang persis sama** terkirim lebih dari sekali tanpa disengaja.
- Periode dedupe: hari WIB untuk foto, bulan WIB untuk growth, minggu eksekusi WIB untuk KPSP. Usulan terakhir memungkinkan reminder tiap Senin selama masih due.
- Aksi dianggap selesai ketika **record baru berhasil tersimpan di tabel database**: foto makan → record di `child_photos`, laporan growth → record di `child_growth_reports`, screening KPSP → record di `child_development_reports`. Upload berkas ke Cloudflare R2 saja **tidak mencukupi**; selama row belum ada di database, cron evaluasi berikutnya tetap menganggap kondisi belum terpenuhi dan akan mengirim reminder kembali.
- Hitung batas periode sekali per run dengan clock yang dapat diinjeksi; gunakan interval `[start, end)`.
- Sukses provider berarti request diterima, bukan bukti banner sudah tampil. Tidak menjanjikan exactly-once delivery.

## 4. Tahap implementasi

### A. Audit skema dan kontrak

- [ ] Periksa migrasi tabel foto, laporan growth/development, tipe timestamp/date, soft-delete, status valid, serta relasi caregiver.
- [ ] Telusuri route upload, service, dan insert database aktual. Endpoint foto dalam diagram arsitektur tidak boleh diasumsikan sama dengan kode.
- [ ] Telusuri create/update/delete growth dan development; gunakan aturan domain KPSP existing bila benar dan disepakati.
- [ ] Inventarisasi tipe notification serta payload Flutter existing agar tidak breaking change.
- [ ] Konfirmasi pertanyaan bagian 8 sebelum menetapkan aturan bisnis.

### B. Eligibility repository

Target utama: [notification_repository.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go).

- [ ] Terima batas periode eksplisit agar query dapat diuji tanpa `now()` tersebar.
- [ ] Foto: gunakan `NOT EXISTS` foto makan valid pada hari WIB, dengan konversi timezone sesuai tipe kolom aktual.
- [ ] Growth: gunakan bulan pengukuran atau input sesuai keputusan; tangani backdated dan laporan deleted/tidak valid.
- [ ] KPSP: terapkan jadwal usia dan tanggal screening yang disetujui, termasuk belum pernah screening, belum cukup umur, due/overdue, dan screening tidak lengkap.
- [ ] Filter anak tidak aktif/deleted dan audience tidak eligible; caregiver ditambahkan hanya bila disetujui.
- [ ] Pertahankan konteks anak sebelum agregasi penerima; jangan menekan reminder anak B hanya karena A selesai.
- [ ] Periksa indeks dan query plan sebelum menambahkan migrasi optimasi.

### C. Service, idempotensi, dan delivery

Target: [notification_service.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/notification_service.go), [notification_repository.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/notification_repository.go), [onesignal.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/pusher/onesignal.go).

- [ ] Audit tracking/inbox existing; reuse jika memenuhi kebutuhan.
- [ ] Jika belum ada, tambahkan ledger/outbox melalui migrasi mengikuti penamaan repository. Kunci unik usulan: `(job_type, recipient_user_id, period_key)`.
- [ ] Simpan status pending/processing/sent/failed/skipped, attempt, retry time, lease expiry, error ringkas, dan provider ID bila tersedia.
- [ ] Claim atomik mencegah worker/replika bersaing; lease expiry memulihkan worker yang mati.
- [ ] Evaluasi ulang eligibility sebelum dispatch/retry; skip bila aksi selesai. Race sesaat antara evaluasi dan pengiriman tetap mungkin dan harus didokumentasikan.
- [ ] Tandai sent hanya setelah provider menerima. Batasi retry dengan backoff, bedakan error permanen/sementara, dan hormati cancellation.
- [ ] Verifikasi dukungan provider/SDK untuk idempotency key stabil. Tanpa itu, crash setelah provider menerima tetapi sebelum ledger tersimpan masih dapat menggandakan push.
- [ ] Selaraskan dedupe dengan batching; retry hanya request gagal dan pertahankan key/komposisi request. Alternatif skala awal: request per penerima.
- [ ] Kredensial kosong harus tercatat disabled/misconfigured, bukan keberhasilan kirim palsu.
- [ ] Jika inbox wajib, simpan inbox dan outbox secara transaksional; inbox tersimpan tidak sama dengan push terkirim.

### D. Scheduler dan lifecycle

Target: [scheduler.go](file:///f:/Project/ProjectLomba/nusagizi_be/internal/scheduler/scheduler.go), [main.go](file:///f:/Project/ProjectLomba/nusagizi_be/cmd/api/main.go).

- [ ] Pertahankan jadwal existing dan cegah registration duplikat.
- [ ] Cegah overlap dalam satu proses; tetap gunakan database claim untuk lintas replika.
- [ ] Verifikasi stop scheduler dipanggil saat shutdown dan pending delivery pulih setelah restart.
- [ ] Pilih single runner atau multi-replica dengan distributed coordination berdasarkan deployment aktual.
- [ ] Tambahkan enable/disable per reminder dan dry-run tanpa push atau status sent.
- [ ] Putuskan catch-up jadwal terlewat. Retry delivery sebaiknya terpisah dari jadwal eligibility agar growth gagal tidak menunggu bulan berikutnya.

### E. Flutter dan closed-loop

- [ ] Cocokkan external ID OneSignal dengan ID pengguna backend; jangan berasumsi sama dengan subject autentikasi.
- [ ] Sepakati `type`, periode, dan konteks anak pada payload; gunakan kontrak existing jika sudah ada.
- [ ] Validasi handler tap, cold start, belum login, multi-anak, dan anak deleted. Backend tetap memeriksa akses anak.
- [ ] Foto: upload/confirm melalui API aktual → record valid tersimpan → anak tidak lagi eligible hari tersebut.
- [ ] Growth: laporan valid untuk bulan yang sesuai → tidak eligible bulan itu.
- [ ] KPSP: screening valid → due dihitung ulang menurut jadwal, bukan sekadar flag sudah klik.
- [ ] Aksi pengguna tanpa melalui notification juga harus menutup siklus yang sama.

## 5. Pengujian

| Area        | Skenario                                                                                             |
| ----------- | ---------------------------------------------------------------------------------------------------- |
| Repository  | Tanpa anak, deleted, multi-anak, caregiver sesuai kebijakan, foto non-makan, laporan invalid/deleted |
| Kalender    | Batas 00:00 WIB, akhir bulan/tahun, backdated growth, tanggal 25, Senin                              |
| KPSP        | Belum usia screening, belum pernah, baru screening, due/overdue, batas usia menurut aturan final     |
| Service     | Kandidat kosong, query error, payload, gagal sebagian, timeout/cancel                                |
| Dedupe      | Run dua kali, dua replika, concurrent claim, lease expiry, restart saat dispatch                     |
| Provider    | Fake sender, no subscriber, retry, konfigurasi kosong, provider menerima tetapi update ledger gagal  |
| Scheduler   | Next execution ketiga expression di Jakarta, disable, shutdown, overlap                              |
| Closed-loop | Eligible → submit API → commit → tidak eligible; anak lain tetap eligible                            |

- [ ] Jalankan `go test ./...` dan pemeriksaan standar repository.
- [ ] Integration test memakai database terisolasi dan fake sender, bukan push produksi.
- [ ] Staging E2E menggunakan akun/perangkat uji OneSignal: trigger → push → tap → submit → evaluasi ulang.
- [ ] Trigger manual bila diperlukan hanya untuk test/internal admin terotorisasi, bukan endpoint publik.

## 6. Observability dan rollout

- Log job, periode WIB, kandidat, claimed, skipped, sukses/gagal, durasi, retry; hindari token/data sensitif anak.
- Alert job tidak berjalan, backlog retry, query gagal, konfigurasi invalid, dan lonjakan kegagalan provider.
- Urutan rollout: migrasi backward-compatible → deploy disabled/dry-run → review kandidat → staging E2E → enable bertahap.
- Rollback dengan disable job/dispatcher terkait, tidak menghapus ledger pending atau histori.
- Pantau tiap jenis reminder; gunakan clock/trigger uji terkontrol untuk verifikasi jadwal bulanan tanpa menunggu tanggal 25.

## 7. Acceptance criteria

- [ ] Jadwal WIB benar dan tidak ada cron duplikat.
- [ ] Eligibility sesuai kontrak, termasuk multi-anak dan KPSP.
- [ ] Record valid menutup siklus; tap/upload gagal tidak dianggap selesai.
- [ ] Retry/restart/multi-replica tidak menyebabkan pengiriman ulang tak terkendali; batas jaminan delivery terdokumentasi.
- [ ] Payload dan deep link tervalidasi bersama Flutter.
- [ ] Notifikasi menu existing tidak mengalami regresi.
- [ ] Test otomatis dan staging lulus sebelum produksi.

## 8. Pertanyaan untuk Anda

1. ✅ **Audience — Keputusan: ibu saja untuk saat ini.**
    - Reminder dikirim hanya kepada pengguna yang memiliki profil ibu (mother_profiles) dengan anak aktif. Caregiver yang terhubung tidak menerima reminder pada tahap ini.
    - **Apa itu opt-out?** Opt-out adalah fitur di dalam aplikasi yang memungkinkan pengguna secara mandiri memilih untuk **mematikan** jenis reminder tertentu, misalnya melalui toggle _"Matikan pengingat foto harian"_ di halaman Pengaturan → Notifikasi. Karena fitur ini tidak ada, semua ibu dan caregiver aktif **selalu** menerima reminder tanpa bisa menonaktifkannya dari aplikasi. Ini adalah keputusan yang disengaja untuk tahap awal; jika di kemudian hari ada permintaan opt-out, perlu menambahkan kolom preferensi di profil pengguna dan menggunakannya sebagai filter tambahan di query eligibility.

2. ✅ **Multi-anak — Keputusan: reminder per anak, nama anak disertakan.**
    - Setiap anak dievaluasi secara terpisah. Jika Budi sudah upload foto tetapi Siti belum, ibu menerima reminder khusus untuk Siti. Dua reminder untuk dua anak yang berbeda bukan duplikasi.

3. ✅ **Foto makan — Keputusan: semua record `child_photos` valid; acuan waktu adalah `created_at` UTC dibandingkan hari kalender WIB berjalan.**
    - Kolom `is_review_required` tidak menjadi filter. Seluruh record yang ada dianggap sah.

4. ✅ **Growth — Keputusan: pakai `measured_at` (bertipe `DATE`); laporan soft-delete dikecualikan.**
    - Data yang dimasukkan Oktober tetapi `measured_at`-nya September dihitung sebagai laporan September. Filter bulan menggunakan rentang tanggal kalender murni tanpa konversi timezone karena tipenya `DATE`.

5. ✅ **KPSP — Keputusan: gunakan `next_check_date` dari laporan screening terbaru per anak.**
    - Kondisi due: `next_check_date < tanggal_hari_ini_WIB`.
    - **Anak dengan `next_check_date = NULL`** (belum pernah screening sama sekali): **diingatkan pada cron Senin berikutnya**. Artinya, anak dengan `NULL` ikut masuk eligibility setiap Senin cron berjalan, dan reminder tetap dikirim sampai screening pertama dilakukan dan `next_check_date` terisi.

6. ✅ **Frekuensi KPSP — Keputusan: kirim setiap Senin selama masih due.**
    - Selama `next_check_date < hari_ini` (atau `NULL`), ibu akan diingatkan kembali setiap Senin. Setelah screening dilakukan dan `next_check_date` diperbarui ke tanggal yang akan datang, reminder otomatis berhenti sampai tanggal tersebut terlewati lagi.

7. ✅ **Inbox — Keputusan: Push OneSignal + simpan record ke tabel `notifications`.**
    - Setiap kali cron mengirim reminder ke pengguna, backend juga menyimpan record ke tabel `notifications` di database.
    - Dengan begitu, pengguna bisa membuka halaman Notifikasi di dalam aplikasi kapan saja dan melihat riwayat reminder yang pernah dikirim, meskipun banner push-nya sudah lama di-dismiss dari HP.
    - Konsekuensi implementasi: service reminder perlu memanggil dua operasi untuk setiap notifikasi — insert ke tabel `notifications` **dan** kirim push via OneSignal. Keduanya tidak berada dalam satu transaksi database; jika push OneSignal gagal setelah insert berhasil, record tetap tersimpan di inbox namun banner tidak muncul di HP. Ini perilaku yang dapat diterima untuk tahap awal.

8. ✅ **Flutter — Keputusan: halaman tujuan per reminder.**

    | Reminder           | Halaman tujuan       |
    | ------------------ | -------------------- |
    | `remind_no_photo`  | `social_mother_page` |
    | `remind_no_growth` | `growth_page`        |
    | `remind_no_kpsp`   | `development_page`   |
    - Payload `type` yang digunakan untuk deep link Flutter masih perlu dikonfirmasi formatnya (apakah string enum, path, atau lainnya) agar konsisten dengan sistem notifikasi yang sudah berjalan.

9. ✅ **Deployment — Keputusan: single container; catch-up tidak diperlukan.**
    - Backend berjalan di satu container. Jika container mati saat jadwal tiba, job dilewati dan berjalan kembali pada jadwal berikutnya. Mekanisme catch-up tidak ditambahkan untuk tahap awal.

10. ✅ **Teks Notifikasi, Pemetaan Database Enum & Routing — Final.**

    | Reminder           | `notification_type` (DB Enum) | Halaman Tujuan (Flutter) | Judul                        | Isi Pesan                                                                        |
    | :----------------- | :---------------------------- | :----------------------- | :--------------------------- | :------------------------------------------------------------------------------- |
    | `remind_no_photo`  | `photo_activity`              | `social_mother_page`     | 📸 Foto Makan Belum Ada!     | "[Nama Anak] belum punya foto makan hari ini. Yuk abadikan menunya!"             |
    | `remind_no_growth` | `growth_reminder`             | `growth_page`            | 📏 Catat Tumbuh Kembang Yuk! | "Data pertumbuhan [Nama Anak] bulan ini belum diisi. Segera catat ya, Bunda!"    |
    | `remind_no_kpsp`   | `development_reminder`        | `development_page`       | 🌟 Waktunya Screening KPSP!  | "Sudah waktunya cek perkembangan [Nama Anak]. Yuk lakukan pemeriksaan sekarang!" |
    - **Placeholder `[Nama Anak]`**: Diisi saat runtime dengan nilai `full_name` dari tabel `children`.
    - **Penyimpanan Database & Status Enum ([`migrations/000011_add_reminder_notification_types.up.sql`](file:///f:/Project/ProjectLomba/nusagizi_be/migrations/000011_add_reminder_notification_types.up.sql))**:
        - `remind_no_photo` menggunakan nilai `photo_activity` (nilai bawaan yang sudah ada).
        - `remind_no_growth` menggunakan nilai baru `growth_reminder`.
        - `remind_no_kpsp` menggunakan nilai baru `development_reminder`.
        - Nilai enum lama `growth_development_reminder` **telah dihapus** dari skema karena sudah tidak relevan.
        - Migrasi menggunakan pola drop & recreate tabel `notifications` dan tipe `notification_type` mengikuti konvensi migrasi `000009`.

## 9. Urutan eksekusi

1. Konfirmasi bisnis, terutama KPSP, audience, multi-anak, inbox.
2. Audit skema dan kontrak API/Flutter secara lengkap.
3. Perbaiki eligibility dan test repository.
4. Implementasikan dedupe/recovery, service, scheduler hardening.
5. Staging E2E dan rollout bertahap.

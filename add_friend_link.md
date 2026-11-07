# Mekanisme Pertemanan Mother Profile — Undangan Langsung Diterima

## Keputusan produk

Dokumen ini menetapkan **Model B** sebagai alur yang dipilih: Mother A membuat undangan, Mother B membuka tautan dan secara eksplisit menekan **Terima undangan**, lalu hubungan pertemanan langsung aktif. **A tidak perlu menyetujui ulang**; pembuatan undangan merupakan persetujuan A, sedangkan tombol Terima undangan merupakan persetujuan B. Membuka atau mem-preview tautan saja tidak membuat hubungan.

**Kebijakan penerima saat ini: siapa pun pemegang tautan boleh menerima**, termasuk orang yang mendapat tautan terusan, asalkan login, mempunyai mother profile yang sah, dan lolos validasi backend. Sistem tidak mengikat undangan ke kontak WhatsApp tertentu. Karena itu, jangan menjanjikan bahwa hanya penerima WhatsApp yang dipilih A yang dapat menebusnya.

> Dokumen ini adalah rancangan yang belum diverifikasi terhadap struktur `nusagizi_be`. Nama endpoint, tipe autentikasi, domain, nama tabel, dan lokasi integrasi adalah contoh usulan; sesuaikan setelah akses backend tersedia. Tidak ada perubahan kode Flutter/backend dalam dokumen ini.

## Alur end-to-end

```text
A login → tekan Bagikan undangan → backend membuat token undangan untuk A
→ aplikasi membuka WhatsApp dengan pesan dan tautan yang sudah terisi
→ A memilih chat dan menekan Kirim
→ pemegang tautan B membuka HTTPS App Link/Universal Link
→ B login/menyelesaikan mother profile bila perlu
→ aplikasi memvalidasi token dan menampilkan profil ringkas A
→ B menekan Terima undangan
→ backend memvalidasi A, B dan token dalam transaksi
→ token dikonsumsi dan relasi pertemanan A–B diaktifkan
→ B melihat status berhasil; A dapat menerima notifikasi informasional
```

**WhatsApp hanyalah kanal berbagi.** `whatsapp_unilink` dapat membantu menyusun URL WhatsApp dengan teks terisi, tetapi tidak membaca daftar kontak, tidak mengirim pesan otomatis, dan tidak menjamin pesan benar-benar terkirim. Sediakan pula salin tautan/share sheet serta penanganan WhatsApp tidak terpasang atau pengguna membatalkan berbagi.

- Token memiliki masa berlaku; **usulan awal 24 jam**. Backend menyimpan waktu kedaluwarsa. Invite yang belum dipakai menjadi tidak berlaku setelah kedaluwarsa.
- **Tidak ada fitur pencabutan invite di backend.** Pengguna berbagi link melalui WhatsApp dan dapat melakukan unsend bila salah mengirim pesan, tetapi unsend hanya memengaruhi pesan WhatsApp; tindakan itu tidak memberi tahu backend dan tidak membatalkan token. Siapa pun yang sudah menyalin/meneruskan link masih dapat menerimanya sampai token kedaluwarsa atau dipakai.
- **Siapa pun yang memegang URL dapat menebusnya** sampai token dipakai atau kedaluwarsa. Tidak ada pemeriksaan nomor WhatsApp. Kebijakan ini disengaja, bukan jaminan bahwa hanya kontak yang dipilih A yang dapat menerima.
- Pengguna tetap harus login dan memiliki mother profile yang berhak bertindak. Bila satu akun memiliki lebih dari satu mother profile, pemilihan profil harus eksplisit dan backend memverifikasi kepemilikannya.
- Jika A dan B sudah berteman, jangan konsumsi token untuk menghasilkan relasi duplikat. Definisikan respons `already_friends` dan biarkan token tetap aktif agar dapat digunakan orang lain sebelum kedaluwarsa.
- Jika A mencoba menerima undangannya sendiri, tolak tanpa mengonsumsi token.
- Jika ada block antarprofil, tolak tanpa mengonsumsi token. Berteman tidak otomatis mengizinkan akses seluruh data anak/kesehatan.
- Undangan yang sudah berhasil ditebus B tidak dapat dipakai C. Retry B setelah respons hilang harus mengembalikan hasil sukses/already accepted yang konsisten, tanpa membuat hubungan kedua kali.

### Contoh risiko penerusan

```text
A mengirim tautan kepada B → B meneruskan kepada C
→ C login dan menekan Terima undangan lebih dahulu
→ C menjadi teman A; B mendapat status undangan sudah digunakan.
```

Ini konsekuensi langsung kebijakan **siapa pun pemegang tautan boleh menerima**. UI A sebaiknya menyatakan: “Siapa pun yang mendapatkan tautan ini dapat menerima undangan Anda. Tautan berlaku untuk satu orang dan dapat diteruskan.” Jangan menampilkan nomor kontak sebagai bukti identitas penebus.

## Kontrak API usulan (belum diverifikasi)

Backend **tidak boleh mempercayai dua `mother_id` yang dikirim bebas dari klien**. Identitas A ditentukan dari autentikasi saat pembuatan invite dan direkam server; identitas B dari autentikasi saat penerimaan. Apabila klien memilih profil aktif, server wajib memvalidasi kepemilikannya.

### Buat undangan

```http
POST /v1/friend-invites
Authorization: Bearer <access-token-A>
```

```json
{
    "share_url": "https://app.example.com/invite/<opaque-token>",
    "expires_at": "<UTC ISO-8601>",
    "max_uses": 1
}
```

Tanggal absolut harus dibuat backend dalam UTC; contoh domain bukan domain produksi. Jangan gunakan jam perangkat sebagai sumber keputusan kedaluwarsa.

### Lihat undangan (tanpa mutasi)

```http
GET /v1/friend-invites/<opaque-token>
Authorization: Bearer <access-token-B>
```

Respons menampilkan status dan **profil ringkas A yang aman dilihat sebelum berteman**. Resolve/GET harus read-only: preview WhatsApp, crawler, dan pemindai tautan tidak boleh menghabiskan token atau menciptakan hubungan. Jika halaman web publik memerlukan preview, gunakan respons publik dengan data yang lebih minimal; jangan tampilkan informasi privat.

### Status hasil terima undangan

Backend mengambil A dari token, B dari sesi, mengecek semua aturan, lalu **mengonsumsi token dan membuat relasi kontak secara atomik**. Hasil yang perlu dibedakan: `accepted`, `already_accepted_by_you` (retry), `already_friends`, `expired`, `used_by_another_profile`, `self_invite`, dan `not_allowed`. Tidak ada status `revoked` karena backend tidak menyediakan fitur pencabutan invite. Gunakan kode HTTP dan kode domain yang konsisten dengan backend saat implementasi. Jangan bocorkan data sensitif lewat error.

> Semua path/payload di atas masih **rancangan**, bukan klaim bahwa endpoint tersebut telah ada di `nusagizi_be`.

## Aturan transaksi dan data backend

Data invite minimal: ID, hash token (jika memungkinkan), ID profil A, waktu dibuat/kedaluwarsa dalam UTC, ID profil penebus bila sudah dipakai, dan waktu penebusan. **Tidak ada kolom `revoked_at`**: pencabutan tidak termasuk requirement. Simpan token mentah hanya saat diperlukan untuk dibagikan; jangan tulis token ke log. Relasi aktif disimpan di tabel `contacts` yang direfactor, sebagai pasangan profil A–B dua arah dengan constraint yang sesuai.

Pada penerimaan, backend perlu mencegah race dua akun dengan locking/conditional update atau transaksi dengan constraint yang sesuai: cek token aktif → klaim token dengan profil penerima dan waktu penerimaan → insert kedua arah kontak → commit bersama. Bila insert gagal, klaim token tidak boleh tertinggal. `accepted_by_mother_profile_id` dipakai untuk membedakan retry dari profil yang sama dengan usaha penerimaan oleh profil lain; dua penerima yang berlomba tidak boleh sama-sama berhasil.

Validasi: token sah/belum kedaluwarsa/belum dipakai, A dan B aktif, B bukan A, kepemilikan profil B, kebijakan block, dan relasi yang sudah ada. Terapkan rate limit pada pembuatan, resolve, serta penerimaan, batas jumlah undangan aktif per profil, mekanisme report/block, dan penghapusan teman. Notifikasi A setelah sukses bersifat informasional dan kegagalannya tidak boleh membatalkan relasi yang sudah committed (gunakan proses pasca-commit/outbox bila tersedia).

## Deep link dan integrasi Flutter

Gunakan tautan **HTTPS** pada domain yang terverifikasi: Android App Links (`assetlinks.json`) dan iOS Universal Links (`apple-app-site-association`). Jika aplikasi belum terpasang, sediakan landing page/store dan instruksi membuka kembali tautan setelah instalasi; App Links biasa **tidak menjamin deferred deep linking**. Jangan gunakan Firebase Dynamic Links untuk implementasi baru karena layanan itu telah dihentikan.

Rute seperti `/invite/:token` ditangani router/deep-link handler. Validasi scheme, host, path, dan panjang token; simpan pending invite selama login/onboarding, lalu resolve ulang ke backend. Tangani cold start, aplikasi yang sudah aktif, klik ganda, dan tautan yang dibuka berkali-kali. Jangan melakukan `POST accept` otomatis dari parser URL, GET, atau build widget.

[social_mother_page.dart](file:///F:/Project/ProjectLomba/nusagizi/lib/features/mother/social/presentation/pages/social_mother_page.dart) dapat menjadi tujuan tampilan preview/hasil, tetapi lebih baik pisahkan parsing deep link, auth gate, state management, use case, dan repository API. Halaman memperlihatkan nama/foto profil ringkas A dan tombol **Terima undangan**; setelah ditekan, tampilkan status berhasil atau alasan gagal yang aman. Implementasinya perlu diselaraskan dengan router dan arsitektur Flutter yang nyata.

## Privasi dan UX

- Beri tahu A bahwa undangan dapat diteruskan dan digunakan siapa pun yang memperolehnya. Jika salah mengirim pesan, A dapat melakukan unsend di WhatsApp, tetapi tindakan tersebut **tidak membatalkan token**; link yang telah disalin/diforward tetap dapat digunakan sampai kedaluwarsa atau diterima.
- B harus melihat siapa pengundang dan menyetujui tindakan dengan tombol eksplisit.
- Penerimaan undangan hanya mengaktifkan hubungan berteman; izin melihat data sensitif tetap mengikuti aturan akses terpisah.
- Batasi profil yang terlihat pada halaman preview; token dalam URL dapat bocor lewat log, analytics, riwayat, referrer, atau screenshot. Hindari pihak ketiga di halaman preview dan gunakan kebijakan referrer yang ketat.
- Jangan meminta izin kontak hanya untuk berbagi tautan WhatsApp. WhatsApp dapat dibuka dengan pesan yang terisi, tetapi A tetap memilih penerima dan mengirim manual.

## Pengujian penerimaan

1. A membuat token, B menerima setelah login → langsung berteman tanpa persetujuan A kedua kalinya.
2. B hanya membuka/preview URL atau crawler mengakses GET → tidak berteman dan token tidak terpakai.
3. B meneruskan URL ke C; C menebus lebih dahulu → C berteman dengan A, B gagal dengan status token terpakai.
4. B menerima dua kali atau jaringan putus setelah commit → hasil konsisten, tidak ada duplikasi.
5. B dan C menerima bersamaan → hanya satu yang berhasil.
6. A mencoba menebus sendiri; akun tanpa profil sah; relasi sudah ada; block → ditangani tanpa konsumsi token yang keliru.
7. Token kedaluwarsa, salah, atau sudah dipakai → status aman dan jelas.
8. WhatsApp tidak terpasang, share dibatalkan, aplikasi belum terpasang, belum login, cold/warm start → alur tidak kehilangan konteks tanpa pemberitahuan.
9. Upaya mengirim ID profil pihak lain atau mengubah owner invite → ditolak backend.
10. Notifikasi gagal → relasi kontak tetap aktif; kesalahan tidak menimbulkan hubungan parsial.

After `nusagizi_be` dapat diakses, verifikasi autentikasi dan kepemilikan mother profile, struktur modul sosial, skema relasi pertemanan yang sudah ada, pola migrasi/transaction, standar endpoint/error/UTC, serta infrastruktur notifikasi. Baru kemudian sesuaikan nama endpoint, model data, dan lapisan Flutter dalam rancangan ini. **Jangan menganggap usulan API di atas sudah tersedia.**

## Implementasi yang perlu dilakukan di backend `nusagizi_be`

Bagian ini telah disesuaikan berdasarkan struktur backend yang ada. Arsitektur yang dipilih adalah **merefactor dan menggunakan tabel `contacts` sebagai penyimpanan relasi teman aktif**, bukan membuat tabel `friendships` baru. Tabel terpisah hanya diperlukan untuk lifecycle undangan karena token dibuat sebelum penerimanya diketahui.

### Temuan struktur yang memengaruhi desain

- Backend menggunakan Go, Gin, PostgreSQL melalui `pgx`, dan routing terdaftar di `cmd/api/main.go`.
- Endpoint terlindungi berada di grup `protected` yang memakai JWT middleware. Middleware menyimpan user terautentikasi di context sebagai `user` dan `user_id`.
- Mother profile diperoleh dari user terautentikasi melalui `MotherProfileRepository.GetByUserID`; jangan menerima pemilik undangan atau penerima sebagai ID bebas dari request.
- Sudah ada modul `internal/handlers`, `internal/services`, `internal/repository`, dan model `internal/models/photos_contacts`.
- Tabel `contacts` saat ini menyimpan relasi mother profile yang dipakai untuk akses/berbagi foto. `POST /contacts` dapat langsung membuat entri berdasarkan `related_mother_profile_id`; jalur ini harus direfactor agar tidak menjadi bypass persetujuan undangan.
- Migrasi database memakai file bernomor berpasangan `.up.sql` / `.down.sql` di `migrations/`.
- Endpoint kontak dan foto didaftarkan pada bagian Modul 6 di `cmd/api/main.go`; service/repository terkait diinisialisasi di bagian wiring pada berkas yang sama.
- `mother_profiles` memiliki `user_id`; users dan mother profiles harus divalidasi dari session, bukan dari ID yang dipercaya dari client.

### Keputusan model data

#### A. `contacts` menjadi relasi teman aktif

Tidak perlu membuat tabel `friendships` baru. Setelah undangan berhasil diterima, simpan relasi sebagai dua row terarah dalam satu transaksi:

```text
contacts(A → B)
contacts(B → A)
```

Dengan begitu, query foto dan daftar kontak yang sudah menggunakan tabel `contacts` tetap memiliki satu sumber relasi sosial aktif. Tambahkan atau sesuaikan constraint agar:

- pasangan terarah `mother_profile_id → related_mother_profile_id` unik;
- profil tidak dapat menambahkan dirinya sendiri;
- pembuatan dua arah tidak menghasilkan duplikasi;
- penghapusan teman menghapus kedua arah secara atomik;
- relasi yang telah ada dapat menghasilkan status `already_friends` tanpa error duplikasi.

Relasi `contacts` harus diperlakukan sebagai hasil persetujuan dua pihak setelah refactor. Jangan menganggap row lama otomatis memiliki bukti persetujuan kedua pihak tanpa kebijakan migrasi yang jelas.

#### B. `friend_invites` hanya menyimpan lifecycle undangan

Tambahkan satu tabel baru untuk data yang tidak cocok ditempatkan di `contacts`, karena ketika token dibuat belum ada profil penerima:

- `friend_invites`: UUID, pemilik `mother_profile_id`, hash token unik, `created_at`, `expires_at`, `accepted_by_mother_profile_id`, dan `accepted_at`.
- **Jangan tambahkan `revoked_at`** karena pencabutan invite tidak termasuk requirement; masa berlaku berakhir melalui `expires_at`.
- Token acak dibuat dengan `crypto/rand`; jangan menyimpan token mentah atau mencatatnya ke log. Semua waktu absolut disimpan dalam UTC dan masa berlaku awal adalah 24 jam.

### 1. Refactor repository dan service kontak

Sesuaikan [`PhotosContactsRepository`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/repository/photos_contacts_repository.go) dan [`PhotosContactsService`](file:///f:/Project/ProjectLomba/nusagizi_be/internal/services/photos_contacts_service.go) agar:

- `CreateContact` tidak lagi menjadi jalur utama untuk membuat friendship tanpa persetujuan penerima;
- pembuatan hubungan aktif dilakukan oleh operasi transaksional `CreateBidirectionalContacts` atau repository friendship-contact yang menggunakan tabel `contacts`;
- operasi tersebut membuat dua row dengan `INSERT ... ON CONFLICT` atau constraint yang sesuai, tetapi tetap memvalidasi pemilik/penerima sebelum insert;
- `DeleteContact` menghapus dua arah sekaligus dan hanya dapat dilakukan oleh pihak yang memiliki relasi;
- daftar contacts tetap mengembalikan hubungan aktif, bukan invite pending;
- status `already_friends` dapat dikembalikan secara eksplisit dan tidak mengonsumsi token secara keliru.

Nama method di atas adalah usulan. Ikuti pola constructor, timeout query, error (`ErrNotFound`, `ErrForbidden`), dan transaksi repository yang sudah dipakai project.

### 2. Tutup jalur bypass `POST /contacts`

Endpoint lama `POST /contacts` menerima `related_mother_profile_id` dan saat ini berpotensi membuat relasi langsung. Setelah mekanisme undangan diterapkan, pilih salah satu kebijakan berikut dan dokumentasikan secara eksplisit:

- **Rekomendasi:** ubah endpoint lama menjadi deprecated dan kembalikan error bahwa relasi hanya dapat dibuat melalui invite; atau
- pertahankan endpoint hanya untuk internal/migrasi dengan otorisasi khusus, bukan untuk client umum.

Jangan membiarkan client membuat `contacts(A → B)` hanya dengan mengirim ID B, karena itu bertentangan dengan Model B dan dapat membuat akses foto sebelum ada persetujuan B. Audit seluruh query foto yang menganggap satu row kontak sudah cukup sebagai izin akses.

### 3. Tambahkan service invite

Buat service khusus, misalnya `internal/services/friend_invite_service.go`, yang bertanggung jawab atas:

- membuat invite berdasarkan mother profile milik user login;
- menghasilkan share URL dari token mentah sekali saja dan menyimpan hash token;
- resolve token secara read-only untuk profil ringkas A;
- menerima invite melalui transaksi yang mengunci row invite;
- mengambil profil B dari authentication context, bukan dari `mother_id` payload;
- memvalidasi token aktif, expiry, self-invite, profil aktif, block bila fitur tersebut tersedia, dan relasi yang sudah ada;
- mengembalikan hasil idempoten seperti `accepted`, `already_accepted_by_you`, `already_friends`, `expired`, `used_by_another_profile`, dan `self_invite`.

Pada accept, satu transaksi database harus melakukan:

1. lookup invite berdasarkan hash dengan row lock (`SELECT ... FOR UPDATE`);
2. validasi status dan identitas A/B;
3. bila sudah berteman, kembalikan `already_friends` sesuai kebijakan tanpa membuat duplikasi;
4. klaim invite secara kondisional dengan `accepted_by_mother_profile_id` dan `accepted_at`;
5. membuat `contacts(A → B)` dan `contacts(B → A)`;
6. commit klaim invite dan kedua kontak secara bersama-sama.

Jika insert salah satu kontak gagal, seluruh transaksi harus rollback. Dua penerima yang berlomba tidak boleh sama-sama berhasil. Retry dari B setelah commit harus menghasilkan status konsisten. Tidak ada operasi revoke atau validasi `revoked_at`.

### 4. Tambahkan model, repository, handler, dan route invite

Buat model domain di `internal/models/friend_invite/` atau lokasi model yang mengikuti konvensi project. Buat repository khusus untuk invite lifecycle; jangan mencampur token invite dengan query akses foto contacts.

Buat `internal/handlers/friend_invite_handler.go` dengan pola handler yang mengambil `*models.User` dari `c.Get("user")`, melakukan binding/validasi, memanggil service, dan memetakan error domain ke format API yang ada.

Daftarkan dependency pada wiring `cmd/api/main.go` dan route pada grup `protected`, misalnya:

- `POST /friend-invites` — membuat undangan;
- `GET /friend-invites/:token` — preview read-only;
- `POST /friend-invites/accept` — menerima undangan.

Tidak ada endpoint revoke. Path di atas masih usulan dan harus diselaraskan dengan prefix API project. GET tidak boleh mengonsumsi token, membuat contacts, atau memicu notifikasi.

### 5. Audit akses foto dan data lama

Karena `contacts` sudah digunakan oleh fitur foto, lakukan audit terhadap:

- `GetContacts`;
- `GetContactChildPhotos`;
- `CheckContactPhotoAccess`;
- query photo shares dan visibility;
- endpoint foto yang menentukan apakah requester adalah contact.

Pastikan relasi berteman tidak otomatis membuka seluruh data anak/kesehatan, dan visibilitas foto tetap mengikuti mekanisme yang sudah ada. Jika desain produk mengharuskan friend tidak langsung mendapat akses foto tertentu, tambahkan pemeriksaan/consent di lapisan foto, bukan mengandalkan keberadaan row contacts saja.

Untuk kontak lama yang dibuat melalui endpoint direct-add, tentukan salah satu kebijakan sebelum migrasi:

- anggap seluruh kontak lama sebagai relasi legacy yang tetap aktif;
- minta re-confirmation dari pihak terkait;
- atau tandai sebagai legacy dan batasi akses baru sampai dikonfirmasi.

Jangan menghapus data lama secara otomatis tanpa audit dampak terhadap photo sharing.

### 6. Notifikasi, keamanan, dan rate limit

Notifikasi kepada A setelah B menerima bersifat informasional dan dikirim setelah transaksi committed. Kegagalan notifikasi tidak boleh membatalkan dua row contacts yang sudah berhasil dibuat. Jangan menganggap outbox tersedia sebelum diverifikasi.

Terapkan rate limit pada pembuatan, resolve, dan accept invite; batasi invite aktif per mother profile; jangan log token mentah; dan gunakan response error yang tidak membocorkan data sensitif. Mekanisme block belum terlihat pada modul contacts saat ini, sehingga cakupannya harus diputuskan sebelum implementasi.

### 7. Pengujian dan dokumentasi

Tambahkan unit/integration test untuk:

- token acak dan hash token;
- resolve GET tanpa mutasi;
- expiry;
- self-invite;
- user tanpa mother profile;
- penerimaan oleh profil yang valid;
- sudah berteman dan retry penerima yang sama;
- dua penerima bersamaan, dengan hanya satu yang berhasil;
- rollback jika pembuatan salah satu row contacts gagal;
- penghapusan relasi dua arah;
- percobaan membuat kontak langsung melalui endpoint lama;
- authorization agar client tidak dapat memalsukan owner/penerima;
- audit bahwa friendship tidak membuka akses foto yang tidak semestinya.

Perbarui `endpoint.md` setelah kontrak final. Deep link dan WhatsApp tetap menjadi tanggung jawab Flutter; backend hanya menghasilkan URL/token dan memvalidasi lifecycle invite.

### Urutan implementasi yang disarankan

1. Tetapkan kebijakan data lama dan apakah friendship otomatis memberi akses foto tertentu.
2. Tambahkan constraint/migrasi `contacts` bila diperlukan, serta tabel `friend_invites`.
3. Refactor endpoint `POST /contacts` agar tidak menjadi bypass.
4. Implementasikan repository/service invite dengan transaksi atomik yang membuat dua row contacts.
5. Tambahkan handler, wiring, route, dan error mapping.
6. Audit query foto dan perilaku `DeleteContact` agar relasi dua arah konsisten.
7. Tambahkan notifikasi pasca-commit, test concurrency/idempotensi, dan dokumentasi API.

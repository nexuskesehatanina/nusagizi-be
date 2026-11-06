-- =========================================================================
-- SEED DATA: notifications
-- Sesuai dengan skema tabel dan ENUM notification_type pada migrations:
-- 000011_add_reminder_notification_types.up.sql
-- =========================================================================

WITH target_user AS (
    SELECT COALESCE(
        (SELECT user_id FROM mother_profiles WHERE id = 'f545662d-feca-453d-bfa2-a19aab224a16'),
        (SELECT id FROM users ORDER BY created_at ASC LIMIT 1),
        '56588e3f-c748-43f8-aad9-168ed3e59ba1'::UUID
    ) AS id
)
INSERT INTO notifications (
    id,
    user_id,
    title,
    message,
    notification_type,
    created_at,
    updated_at
)
SELECT
    gen_random_uuid(),
    tu.id,
    v.title,
    v.message,
    v.notification_type::notification_type,
    v.created_at,
    v.updated_at
FROM target_user tu
CROSS JOIN (
    VALUES
        (
            'Waktunya Makan Siang!',
            'Jangan lupa untuk menyiapkan dan mencatat menu makan siang bergizi untuk si kecil hari ini.',
            'meal_reminder',
            now() - interval '2 hours',
            now() - interval '2 hours'
        ),
        (
            'Jadwal Makan Selesai Dicatat',
            'Menu makan si kecil telah berhasil dikonfirmasi dan dicatat ke dalam laporan harian.',
            'meal_checklist_activity',
            now() - interval '5 hours',
            now() - interval '5 hours'
        ),
        (
            'Pencapaian Luar Biasa!',
            'Selamat! Anda telah berhasil mencatatkan rekor (streak) memantau nutrisi selama 5 hari berturut-turut.',
            'achievement',
            now() - interval '1 day',
            now() - interval '1 day'
        ),
        (
            'Pengingat Pengukuran Pertumbuhan',
            'Waktunya mencatat data berat dan tinggi badan si kecil bulan ini untuk memantau status gizi.',
            'growth_reminder',
            now() - interval '2 days',
            now() - interval '2 days'
        ),
        (
            'Pengingat Evaluasi Tumbuh Kembang',
            'Sudah waktunya mengisi asesmen KPSP bulan ini untuk memastikan perkembangan anak sesuai usia.',
            'development_reminder',
            now() - interval '3 days',
            now() - interval '3 days'
        ),
        (
            'Catatan Dokter Baru',
            'Resep dan ringkasan pemeriksaan dari dr. Spesialis Anak telah berhasil ditambahkan.',
            'doctor_activity',
            now() - interval '4 days',
            now() - interval '4 days'
        ),
        (
            'Foto Makan Baru dari Pengasuh',
            'Pengasuh telah menambahkan foto makan baru untuk si kecil. Yuk lihat momennya!',
            'photo_activity',
            now() - interval '5 days',
            now() - interval '5 days'
        ),
        (
            'Daftar Belanja Siap!',
            'Bahan makanan untuk kebutuhan menu rekomendasi minggu ini telah diperbarui di daftar belanja.',
            'shop_activity',
            now() - interval '6 days',
            now() - interval '6 days'
        ),
        (
            'Undangan Pengasuh Diterima',
            'Pengasuh telah menerima undangan Anda untuk berkolaborasi dalam pemantauan nutrisi anak.',
            'invitation_activity',
            now() - interval '1 week',
            now() - interval '1 week'
        ),
        (
            'Menu Baru Tersedia',
            'Ada inspirasi menu baru untuk minggu ini! Cek menu rekomendasi AI yang disesuaikan dengan kondisi anak.',
            'new_menu_reminder',
            now() - interval '1 week 2 days',
            now() - interval '1 week 2 days'
        )
) AS v(title, message, notification_type, created_at, updated_at);
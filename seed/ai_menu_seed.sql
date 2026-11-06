-- =========================================================================
-- SEED DATA: 7-DAY AI MENU GENERATION RESULT (meals_1.json - meals_7.json)
-- Periode: 2026-10-29 s/d 2026-11-04
-- =========================================================================

BEGIN;


DO $$
DECLARE
    r_id UUID;
    rep_id UUID;
BEGIN


    -- ----------------------------------------------------
    -- HARI 1 (2026-10-29)
    -- ----------------------------------------------------
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('0c4b4722-a02d-46d4-8d25-d420ba2b7f89', '2026-10-29', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('88e88505-c619-4e95-9e7a-7749d9539468', '2026-10-29', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-10-29', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-10-29', 0, 0, 0, 0,
        94.0, 59.0, 84.0, 28.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi putih, Ikan mujahir kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi putih, Ikan mujahir kukus', 'breakfast', 'nasi lembek', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.34 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        204.7, 5.5, 11.5, 22.5, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '3.5 sdm (35g)', 'karbo', 1, 34.6, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '2 potong (63g)', 'karbo', 2, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2.5 potong (63g)', 'karbo', 3, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2 potong (63g)', 'karbo', 4, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR048', '0.5 potong (19g)', 'protein', 1, 18.6, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR206', '0.5 potong (17g)', 'protein', 2, 17.4, 13.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR012', '0.5 potong (18g)', 'protein', 3, 18.3, 14.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.75 potong (32g)', 'protein', 4, 31.9, 31.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '2.25 sdm (11g)', 'lemak', 1, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '2.25 sdm (11g)', 'lemak', 2, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '2.25 sdm (11g)', 'lemak', 3, 10.9, 10.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '1.75 genggam (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.75 batang (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.25 potong (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur semua bumbu, lumuri $Protein rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Karbo (3.5 sdm (35g)) (≈ 4.5 sdm nasi/bubur matang) bersama bawang merah hingga lunak. Dimasak jadi bubur dengan kaldu', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (0.5 potong (19g)) bersama jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak tanpa penutup, jangan lebih dari 5 menit agar tidak berbau dan getir.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Kukus $Sayur (1.75 genggam (18g)) tanpa bumbu tambahan hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (2.25 sdm (11g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Potong seukuran gigitan anak, sajikan sebagai nasi lembek.', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1.38 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '0.19 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar putih kukus, Ikan patin tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar putih kukus, Ikan patin tumis', 'lunch', 'nasi lembek', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.34 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        162.6, 3.5, 12.1, 12.6, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2 potong (63g)', 'karbo', 1, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.75 potong (52g)', 'karbo', 2, 51.7, 56.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.75 sdm (17g)', 'karbo', 3, 16.8, 33.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.5 potong (35g)', 'karbo', 4, 35.3, 38.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR053', '0.5 potong (19g)', 'protein', 1, 18.6, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '0.5 potong (18g)', 'protein', 2, 17.9, 14.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.75 potong (29g)', 'protein', 3, 29.0, 29.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '0.5 potong (16g)', 'protein', 4, 15.8, 12.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '2.25 sdm (11g)', 'lemak', 1, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '2.25 sdm (11g)', 'lemak', 2, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '2.25 sdm (11g)', 'lemak', 3, 10.9, 10.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR038', '1.75 genggam (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR202', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '1.75 genggam (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur semua bumbu, lumuri $Protein rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (2 potong (63g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Tumis $Protein (0.5 potong (19g)) bersama bawang merah, kunyit hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Pakai daun muda saja, masak singkat maksimal 3 menit - terlalu lama membuat pahit.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Kukus $Sayur (1.75 genggam (18g)) tanpa bumbu tambahan hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (2.25 sdm (11g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Potong seukuran gigitan anak, sajikan sebagai nasi lembek.', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.19 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.74 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Sesi: dinner (Singkong rebus, Ikan kembung tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Singkong rebus, Ikan kembung tumis', 'dinner', 'nasi lembek', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.34 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        188.7, 4.6, 11.5, 19.6, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2.5 potong (63g)', 'karbo', 1, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '2 potong (63g)', 'karbo', 2, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '3 sdm (30g)', 'karbo', 3, 30.1, 60.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2 potong (63g)', 'karbo', 4, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR202', '0.5 potong (19g)', 'protein', 1, 18.6, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '0.75 potong (20g)', 'protein', 2, 19.9, 15.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '0.75 potong (22g)', 'protein', 3, 22.5, 18.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1 potong (36g)', 'protein', 4, 36.5, 36.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '2.25 sdm (11g)', 'lemak', 1, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '2.25 sdm (11g)', 'lemak', 2, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '2.25 sdm (11g)', 'lemak', 3, 10.9, 10.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR071', '0.75 potong (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '1.75 genggam (18g)', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.25 potong (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Campur bumbu, lumuri rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Karbo (2.5 potong (63g)) bersama kayu manis hingga lunak. Haluskan setelah empuk', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Tumis $Protein (0.5 potong (19g)) bersama bawang merah, kunyit hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Rebus air mendidih 10-15 menit TANPA penutup, buang air rebusan pertama (membuang rasa pahit dan senyawa sianida), baru diolah.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Kukus $Sayur (0.75 potong (18g)) tanpa bumbu tambahan hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (2.25 sdm (11g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Potong seukuran gigitan anak, sajikan sebagai nasi lembek.', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.19 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.74 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.19 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Selingan: morning_snack (Rainbow Fruit Yogurt Cup)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Rainbow Fruit Yogurt Cup', 'morning_snack', 'Lunak, potongan kecil', '20 menit', '[''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'']',
        26.4, 1.1, 0.6, 4.4, false, 'https://images.unsplash.com/photo-1488477181946-6428a0291777'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR200', '23.2g', 's1a-0', 1, 23.2, 23.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER073', '0.25 potong (12g)', 's1b-0', 1, 11.6, 11.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '0.25 buah (12g)', 's1b-0', 2, 11.9, 11.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '9.4g', 's1b-0', 3, 9.4, 9.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '0.25 buah (11g)', 's1b-0', 4, 10.9, 10.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER054', '0.25 potong (12g)', 's1c-0', 1, 11.6, 11.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER200', '8.7g', 's1d-0', 1, 8.7, 8.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER201', '10.6g', 's1d-0', 2, 10.6, 10.6);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Potong buah mendekati waktu makan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Yogurt plain (23.2g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Pepaya (0.25 potong (12g)): cuci -> potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Mangga (0.25 potong (12g)): cuci -> potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Melon (8.7g): cuci -> potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Satukan semua bahan. Tekstur akhir: Lunak, potongan kecil.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Sajikan: Cup bening berlapis.', '');
    -- Resep Selingan: afternoon_snack (Bola Ubi Ungu Kacang Merah)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Bola Ubi Ungu Kacang Merah', 'afternoon_snack', 'Lembut, mudah hancur', '20 menit', '[''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        69.5, 2.5, 1.1, 12.9, false, 'https://images.unsplash.com/photo-1509440159596-0249088772ff'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR200', '1 potong (28g)', 's2a-0', 1, 28.1, 30.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '0.75 potong (22g)', 's2a-0', 2, 22.1, 24.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '0.75 potong (21g)', 's2a-0', 3, 21.3, 23.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1 potong (31g)', 's2a-0', 4, 31.2, 34.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR026', '0.5 sdm (8g)', 's2b-0', 1, 8.0, 16.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR014', '0.5 sdm (8g)', 's2b-0', 2, 7.9, 15.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR017', '1.5 sdm (18g)', 's2b-0', 3, 18.1, 36.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR032', '2.5 sdm (26g)', 's2b-0', 4, 25.8, 51.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '0.5 sdm (8g)', 's2c-0', 1, 8.0, 8.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Dapat disiapkan dalam batch kecil.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Ubi ungu (1 potong (28g)): kukus hingga lunak.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Kacang merah matang (0.5 sdm (8g)): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Santan (0.5 sdm (8g)): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Satukan semua bahan. Tekstur akhir: Lembut, mudah hancur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Sajikan: Bola pipih/oval.', '');

    -- ----------------------------------------------------
    -- HARI 2 (2026-10-30)
    -- ----------------------------------------------------
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('0c4b4722-a02d-46d4-8d25-d420ba2b7f89', '2026-10-30', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('88e88505-c619-4e95-9e7a-7749d9539468', '2026-10-30', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-10-30', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-10-30', 0, 0, 0, 0,
        94.0, 59.0, 84.0, 28.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi putih, Ikan bawal tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi putih, Ikan bawal tumis', 'breakfast', 'nasi lembek', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.34 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        201.7, 5.5, 11.3, 21.9, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '3.5 sdm (35g)', 'karbo', 1, 34.6, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '2 potong (63g)', 'karbo', 2, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2.5 potong (63g)', 'karbo', 3, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2 potong (63g)', 'karbo', 4, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR012', '0.5 potong (19g)', 'protein', 1, 18.6, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR202', '0.5 potong (16g)', 'protein', 2, 16.5, 13.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR206', '0.5 potong (18g)', 'protein', 3, 17.7, 14.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.75 potong (32g)', 'protein', 4, 32.4, 32.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '2 sdm (10g)', 'lemak', 1, 10.5, 10.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '2.25 sdm (11g)', 'lemak', 2, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 3, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR141', '0.75 genggam (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR207', '1.25 sdm (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Campur bumbu, lumuri rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Karbo (3.5 sdm (35g)) (≈ 4.5 sdm nasi/bubur matang) bersama bawang merah hingga lunak. Dimasak jadi bubur dengan kaldu', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Tumis $Protein (0.5 potong (19g)) bersama bawang merah, kunyit hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Rebus air mendidih 1-2 menit tanpa penutup lalu tiriskan, mengurangi rasa pahit. Sajikan segera; jangan disimpan atau dipanaskan ulang (nitrat berubah jadi nitrit, risiko methaemoglobinaemia).', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Kukus $Sayur (0.75 genggam (18g)) tanpa bumbu tambahan hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (2 sdm (10g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Potong seukuran gigitan anak, sajikan sebagai nasi lembek.', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1.38 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.19 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar putih kukus, Ikan cakalang kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar putih kukus, Ikan cakalang kukus', 'lunch', 'nasi lembek', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.34 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        150.5, 3.5, 10.9, 12.2, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2 potong (63g)', 'karbo', 1, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.75 potong (52g)', 'karbo', 2, 51.7, 56.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.75 sdm (17g)', 'karbo', 3, 16.8, 33.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.5 potong (35g)', 'karbo', 4, 35.3, 38.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR019', '0.5 potong (19g)', 'protein', 1, 18.6, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR068', '1.25 potong (35g)', 'protein', 2, 35.4, 28.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR048', '0.75 potong (20g)', 'protein', 3, 19.5, 15.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR031', '18.5g', 'protein', 4, 18.5, 13.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '2 sdm (10g)', 'lemak', 1, 10.5, 10.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '2.25 sdm (11g)', 'lemak', 2, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 3, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.75 batang (18g)', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Campur bumbu, lumuri rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (2 potong (63g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (0.5 potong (19g)) bersama jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak tanpa penutup maksimal 3-4 menit; terlalu lama membuat bau dan getir.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Kukus $Sayur (18.3g) tanpa bumbu tambahan hingga lunak. Sesuaikan ukuran potongan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (2 sdm (10g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Potong seukuran gigitan anak, sajikan sebagai nasi lembek.', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.19 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.19 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: dinner (Singkong kukus, Sup ikan bandeng)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Singkong kukus, Sup ikan bandeng', 'dinner', 'nasi lembek', '45 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.34 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        186.6, 3.8, 11.4, 19.3, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2.5 potong (63g)', 'karbo', 1, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '2 potong (63g)', 'karbo', 2, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '3 sdm (30g)', 'karbo', 3, 30.1, 60.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2 potong (63g)', 'karbo', 4, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '0.5 potong (19g)', 'protein', 1, 18.6, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR202', '0.5 potong (17g)', 'protein', 2, 17.4, 13.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '0.75 potong (21g)', 'protein', 3, 21.0, 16.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.75 potong (34g)', 'protein', 4, 34.1, 34.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '2 sdm (10g)', 'lemak', 1, 10.5, 10.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '2.25 sdm (11g)', 'lemak', 2, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 3, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '18.3g', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR141', '0.75 genggam (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Campur bumbu, lumuri rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (2.5 potong (63g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Rebus $Protein (0.5 potong (19g)) bersama jahe hingga lunak. Cocok untuk bubur', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Tumis $Sayur (18.3g) bersama bawang merah hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (2 sdm (10g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Potong seukuran gigitan anak, sajikan sebagai nasi lembek.', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.19 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.73 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Selingan: morning_snack (Bubur Apel Kayu Manis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Bubur Apel Kayu Manis', 'morning_snack', 'Puree/bubur halus', '20 menit', '[''Memakai resep kelompok umur 6-8 (lebih muda dari anak) karena semua resep kelompok umur ini sudah terpakai dalam 3 hari terakhir.'', ''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'']',
        31.4, 0.3, 0.2, 7.0, false, 'https://images.unsplash.com/photo-1541518763669-27fef04b14ea'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '55.0g', 's1a-0', 1, 55.0, 55.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '1.25 buah (64g)', 's1a-0', 2, 64.0, 64.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER073', '1.25 potong (68g)', 's1a-0', 3, 68.2, 68.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '1.5 buah (70g)', 's1a-0', 4, 69.7, 69.7);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Apel dapat dikukus sebelumnya.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Apel (55.0g): rebus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Kayu manis batang (1 potong kecil): rebus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Satukan semua bahan. Tekstur akhir: Puree/bubur halus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Sajikan: Mangkuk kecil.', '');
    -- Resep Selingan: afternoon_snack (Pizza Mini Ayam Tomat Brokoli)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Pizza Mini Ayam Tomat Brokoli', 'afternoon_snack', 'Lembut', '20 menit', '[''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        138.0, 7.0, 6.7, 12.6, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AP004', '21.6g', 's2a-0', 1, 21.6, 21.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '21.6g', 's2b-0', 1, 21.6, 16.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR007', '0.0g', 's2b-0', 2, NULL, NULL);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR161', '0.25 buah (13g)', 's2c-0', 1, 12.9, 7.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR154', '12.9g', 's2c-0', 2, 12.9, 7.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR008', '0.75 genggam (13g)', 's2c-0', 3, 12.9, 7.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '12.9g', 's2c-0', 4, 12.9, 7.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR201', '4.3g', 's2d-0', 1, 4.3, 4.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '8.6g', 's2e-0', 1, 8.6, 5.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '0.75 batang (9g)', 's2e-0', 2, 8.6, 5.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '8.6g', 's2e-0', 3, 8.6, 5.2);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Topping dapat disiapkan sebelumnya.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Roti tawar (21.6g): potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Ayam (21.6g): kukus/tumis.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Tomat (0.25 buah (13g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Keju pasteurisasi (4.3g): potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Brokoli (8.6g): potong -> kukus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Satukan semua bahan. Tekstur akhir: Lembut.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 8, 'Sajikan: Segitiga kecil.', '');

    -- ----------------------------------------------------
    -- HARI 3 (2026-10-31)
    -- ----------------------------------------------------
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('0c4b4722-a02d-46d4-8d25-d420ba2b7f89', '2026-10-31', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('88e88505-c619-4e95-9e7a-7749d9539468', '2026-10-31', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-10-31', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-10-31', 0, 0, 0, 0,
        94.0, 59.0, 84.0, 28.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi putih, Ikan lele tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi putih, Ikan lele tumis', 'breakfast', 'nasi lembek', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.34 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        205.0, 5.4, 11.9, 22.1, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '3.5 sdm (35g)', 'karbo', 1, 34.6, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '2 potong (63g)', 'karbo', 2, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2.5 potong (63g)', 'karbo', 3, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2 potong (63g)', 'karbo', 4, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '0.5 potong (19g)', 'protein', 1, 18.6, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR206', '0.5 potong (16g)', 'protein', 2, 16.5, 13.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '0.5 potong (16g)', 'protein', 3, 16.5, 13.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.75 potong (30g)', 'protein', 4, 30.2, 30.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '2.25 sdm (11g)', 'lemak', 1, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '2.25 sdm (11g)', 'lemak', 2, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '2.25 sdm (11g)', 'lemak', 3, 10.9, 10.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '18.3g', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur semua bumbu, lumuri $Protein rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (3.5 sdm (35g)) (≈ 4.5 sdm nasi/bubur matang) bersama bawang merah hingga lunak. Dapat dibuat bubur/nasi lembek', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Tumis $Protein (0.5 potong (19g)) bersama bawang merah, kunyit hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak singkat tanpa penutup (maksimal 3 menit) agar warna tetap hijau dan tidak pahit. Sajikan segera; jangan disimpan atau dipanaskan ulang (nitrat berubah jadi nitrit, risiko methaemoglobinaemia).', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Kukus $Sayur (18.3g) tanpa bumbu tambahan hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (2.25 sdm (11g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Potong seukuran gigitan anak, sajikan sebagai nasi lembek.', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1.38 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar putih kukus, Daging Sapi kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar putih kukus, Daging Sapi kukus', 'lunch', 'nasi lembek', '45 menit', 'Marinasi: 1 sdt jeruk nipis, 1/4 ruas jahe parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.34 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        178.0, 3.1, 14.5, 11.5, false, 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2 potong (63g)', 'karbo', 1, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.75 potong (52g)', 'karbo', 2, 51.7, 56.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.75 sdm (17g)', 'karbo', 3, 16.8, 33.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.5 potong (35g)', 'karbo', 4, 35.3, 38.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR024', '0.75 potong (20g)', 'protein', 1, 19.8, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR031', '17.6g', 'protein', 2, 17.6, 13.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '19.0g', 'protein', 3, 19.0, 14.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '0.5 potong (17g)', 'protein', 4, 17.3, 13.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '2.25 sdm (11g)', 'lemak', 1, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '2.25 sdm (11g)', 'lemak', 2, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '2.25 sdm (11g)', 'lemak', 3, 10.9, 10.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.25 potong (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR154', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR161', '0.25 buah (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR008', '1 genggam (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt jeruk nipis, 1/4 ruas jahe parut. Potong dadu 1.5cm. Lumuri bumbu 15 menit. Rebus/presto 20 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (2 potong (63g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (0.75 potong (20g)) bersama bawang merah, jahe hingga lunak. Pastikan matang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Rebus $Sayur (1.25 potong (18g)) bersama bawang merah hingga lunak. Cocok untuk puree', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (2.25 sdm (11g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Potong seukuran gigitan anak, sajikan sebagai nasi lembek.', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.19 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.79 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Sesi: dinner (Singkong rebus, Ikan teri kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Singkong rebus, Ikan teri kukus', 'dinner', 'nasi lembek', '45 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.34 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        179.9, 2.5, 11.1, 20.3, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2.5 potong (63g)', 'karbo', 1, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '2 potong (63g)', 'karbo', 2, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '3 sdm (30g)', 'karbo', 3, 30.1, 60.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2 potong (63g)', 'karbo', 4, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR068', '0.5 potong (19g)', 'protein', 1, 18.6, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR057', '0.25 potong (10g)', 'protein', 2, 9.6, 7.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR048', '0.25 potong (10g)', 'protein', 3, 10.2, 8.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR031', '9.7g', 'protein', 4, 9.7, 7.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '2.25 sdm (11g)', 'lemak', 1, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '2.25 sdm (11g)', 'lemak', 2, 10.7, 10.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '2.25 sdm (11g)', 'lemak', 3, 10.9, 10.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR211', '18.3g', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.75 batang (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Campur bumbu, lumuri rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Karbo (2.5 potong (63g)) bersama kayu manis hingga lunak. Haluskan setelah empuk', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (0.5 potong (19g)) bersama jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Rebus $Sayur (18.3g) bersama bawang merah hingga lunak. Jangan terlalu lama agar tidak lembek.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (2.25 sdm (11g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Potong seukuran gigitan anak, sajikan sebagai nasi lembek.', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.19 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.19 g (acuan: 1 iris tipis per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.73 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Selingan: morning_snack (Cup Yogurt Mangga Chia)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Cup Yogurt Mangga Chia', 'morning_snack', 'Lembut, gel halus', '20 menit', '[''Memakai resep kelompok umur 9-11 (lebih muda dari anak) karena semua resep kelompok umur ini sudah terpakai dalam 3 hari terakhir.'', ''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'']',
        36.3, 1.4, 1.3, 4.8, false, 'https://images.unsplash.com/photo-1488477181946-6428a0291777'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR200', '27.8g', 's1a-0', 1, 27.8, 27.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER054', '0.5 potong (23g)', 's1b-0', 1, 23.2, 23.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER073', '0.5 potong (26g)', 's1b-0', 2, 26.2, 26.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '0.5 buah (27g)', 's1b-0', 3, 26.8, 26.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '0.5 buah (25g)', 's1b-0', 4, 24.6, 24.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR200', '2.0g', 's1c-0', 1, 2.0, 4.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR032', '0.5 sdm (5g)', 's1c-0', 2, 4.8, 9.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR014', '1.5g', 's1c-0', 3, 1.5, 3.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR017', '0.25 sdm (3g)', 's1c-0', 4, 3.4, 6.8);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Buat segar. Chia wajib direndam air sampai mengembang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Yogurt plain (27.8g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Mangga (0.5 potong (23g)): kupas/cuci -> haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Biji chia (2.0g): direndam air.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Satukan semua bahan. Tekstur akhir: Lembut, gel halus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Sajikan: Cup dua lapis.', '');
    -- Resep Selingan: afternoon_snack (Puree Alpukat Mangga Yogurt)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Puree Alpukat Mangga Yogurt', 'afternoon_snack', 'Puree halus', '20 menit', '[''Memakai resep kelompok umur 6-8 (lebih muda dari anak) karena semua resep kelompok umur ini sudah terpakai dalam 3 hari terakhir.'', ''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        35.9, 0.8, 1.8, 4.4, false, 'https://images.unsplash.com/photo-1488477181946-6428a0291777'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER001', '0.75 sdm (22g)', 's2a-0', 1, 22.0, 22.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER200', '55.0g', 's2a-0', 2, 55.0, 55.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '0.75 buah (42g)', 's2a-0', 3, 41.6, 41.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '0.75 buah (38g)', 's2a-0', 4, 38.2, 38.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER054', '0.5 potong (16g)', 's2b-0', 1, 16.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER073', '0.25 potong (19g)', 's2b-0', 2, 18.7, 18.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR200', '16.5g', 's2c-0', 1, 16.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Buat segar.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Alpukat (0.75 sdm (22g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Mangga (0.5 potong (16g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Yogurt plain pasteurisasi (16.5g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Satukan semua bahan. Tekstur akhir: Puree halus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Sajikan: Dua warna dalam mangkuk kecil.', '');

    -- ----------------------------------------------------
    -- HARI 4 (2026-11-01)
    -- ----------------------------------------------------
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('0c4b4722-a02d-46d4-8d25-d420ba2b7f89', '2026-11-01', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('88e88505-c619-4e95-9e7a-7749d9539468', '2026-11-01', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '88e88505-c619-4e95-9e7a-7749d9539468', '2026-11-01', 0, 0, 0, 0,
        27.0, 23.0, 64.0, 42.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi merah, Daging Ayam kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi merah, Daging Ayam kukus', 'breakfast', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt jeruk nipis, 1 siung bawang putih, 1/4 ruas kunyit, 1 siung bawang merah, sejumput garam. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.07 g lagi (dari jatah 0.27 g) dan gula maksimal 0.1 g untuk sesi makan ini.',
        371.1, 9.6, 32.2, 15.8, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR013', '2.25 sdm (23g)', 'karbo', 1, 23.0, 45.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2.25 sdm (23g)', 'karbo', 2, 22.7, 45.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1.75 potong (50g)', 'karbo', 3, 49.5, 54.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2 potong (48g)', 'karbo', 4, 47.6, 52.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '52.7g', 'protein', 1, 52.7, 39.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '1.5 butir (77g)', 'protein', 2, 77.3, 58.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR024', '1.75 potong (55g)', 'protein', 3, 54.8, 41.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1.5 potong (48g)', 'protein', 4, 48.0, 38.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 2, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 3, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 4, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '2.75 genggam (28g)', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '27.5g', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '2.75 batang (28g)', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.75 potong (28g)', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt jeruk nipis, 1 siung bawang putih, 1/4 ruas kunyit, 1 siung bawang merah, sejumput garam. Haluskan bumbu, lumuri $Protein. Diamkan 20 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Karbo (2.25 sdm (23g)) (≈ 3 sdm nasi/bubur matang) bersama bawang putih, bawang merah hingga lunak. Dimasak jadi bubur dengan kaldu', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (52.7g) bersama bawang putih, bawang merah, jahe hingga lunak. Cocok untuk MPASI', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak tanpa penutup, jangan lebih dari 5 menit agar tidak berbau dan getir.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Kukus $Sayur (2.75 genggam (28g)) bersama bawang putih hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Garam', 'sejumput kecil');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '0.53 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar rebus, Ikan bandeng tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar rebus, Ikan bandeng tumis', 'lunch', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/2 ruas jahe parut, 1 siung bawang putih, 1 siung bawang merah halus. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.27 g dan gula maksimal 0.1 g untuk sesi makan ini.',
        302.4, 8.6, 23.6, 17.1, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2.25 potong (70g)', 'karbo', 1, 69.7, 76.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2.75 potong (85g)', 'karbo', 2, 84.9, 93.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2.25 sdm (23g)', 'karbo', 3, 22.7, 45.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2 potong (48g)', 'karbo', 4, 47.5, 52.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1.5 potong (45g)', 'protein', 1, 44.9, 35.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR202', '1.5 potong (42g)', 'protein', 2, 42.0, 33.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '1.75 potong (51g)', 'protein', 3, 50.7, 40.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.75 potong (74g)', 'protein', 4, 74.2, 74.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 2, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 3, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 4, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR038', '2.75 genggam (28g)', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR202', '27.5g', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '2.75 genggam (28g)', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '27.5g', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/2 ruas jahe parut, 1 siung bawang putih, 1 siung bawang merah halus. Campur bumbu, lumuri rata. Diamkan 15 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Karbo (2.25 potong (70g)) bersama kayu manis hingga lunak. Haluskan setelah empuk', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Tumis $Protein (1.5 potong (45g)) bersama bawang putih, bawang merah, kunyit hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Pakai daun muda saja, masak singkat maksimal 3 menit - terlalu lama membuat pahit.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tumis $Sayur (2.75 genggam (28g)) bersama bawang putih, bawang merah hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/2 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.21 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.45 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: dinner (Kentang rebus, Telur ayam ras orak-arik)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Kentang rebus, Telur ayam ras orak-arik', 'dinner', 'lunak (tim)', '40 menit', 'Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.27 g dan gula maksimal 0.1 g untuk sesi makan ini.',
        263.9, 5.9, 24.3, 11.9, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR013', '3.25 potong (94g)', 'karbo', 1, 94.5, 103.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2 potong (62g)', 'karbo', 2, 61.9, 68.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.75 sdm (16g)', 'karbo', 3, 16.5, 33.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.75 potong (51g)', 'karbo', 4, 50.8, 55.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '0.5 butir (30g)', 'protein', 1, 29.7, 22.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '20.2g', 'protein', 2, 20.2, 15.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR053', '0.75 potong (22g)', 'protein', 3, 21.7, 17.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.75 potong (34g)', 'protein', 4, 33.8, 33.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 2, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 3, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 4, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR071', '1 potong (28g)', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '2.75 genggam (28g)', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '27.5g', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.75 potong (28g)', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. Rebus $Karbo (3.25 potong (94g)) bersama bawang putih, kunyit hingga lunak. Cocok untuk puree', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Orak-arik $Protein (0.5 butir (30g)) bersama bawang putih, bawang merah hingga lunak. Masak hingga matang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. PRA-OLAH $Sayur: Rebus air mendidih 10-15 menit TANPA penutup, buang air rebusan pertama (membuang rasa pahit dan senyawa sianida), baru diolah.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Rebus $Sayur (1 potong (28g)) bersama bawang putih, bawang merah hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1.89 g (acuan: 0.5 siung per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.94 g (acuan: 1 iris tipis per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1.19 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Selingan: morning_snack (Smoothie Bowl Naga Pisang Yogurt)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Smoothie Bowl Naga Pisang Yogurt', 'morning_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 82 g matang (50% kapasitas lambung).'']',
        71.4, 2.1, 2.3, 11.4, false, 'https://images.unsplash.com/photo-1488477181946-6428a0291777'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER012', '32.7g', 's1a-0', 1, 32.7, 32.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '1 buah (47g)', 's1a-0', 2, 47.4, 47.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '1 buah (52g)', 's1a-0', 3, 51.6, 51.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER200', '68.3g', 's1a-0', 4, 68.3, 68.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER087', '0.5 buah (20g)', 's1b-0', 1, 19.6, 19.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '43.7g', 's1b-0', 2, 43.7, 43.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR200', '26.2g', 's1c-0', 1, 26.2, 26.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR200', '2.0g', 's1d-0', 1, 2.0, 4.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR032', '0.5 sdm (5g)', 's1d-0', 2, 4.8, 9.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR014', '1.5g', 's1d-0', 3, 1.5, 3.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Sebaiknya dibuat segar. Chia wajib direndam air sampai mengembang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Buah naga (32.7g): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Pisang (0.5 buah (20g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Yogurt plain (26.2g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Biji chia (2.0g): rendam air.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Satukan semua bahan. Tekstur akhir: Kental, lembut.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Sajikan: Mangkuk pola warna.', '');
    -- Resep Selingan: afternoon_snack (Rainbow Onigiri Ayam Sayur)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Rainbow Onigiri Ayam Sayur', 'afternoon_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 82 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        165.8, 7.7, 7.2, 18.1, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2 sdm (21g)', 's2a-0', 1, 21.0, 42.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '21.0g', 's2b-0', 1, 21.0, 15.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '0.0g', 's2b-0', 2, NULL, NULL);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '0.75 potong (13g)', 's2c-0', 1, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR154', '12.6g', 's2c-0', 2, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR161', '0.25 buah (13g)', 's2c-0', 3, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR008', '0.75 genggam (13g)', 's2c-0', 4, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '12.6g', 's2d-0', 1, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.25 batang (13g)', 's2d-0', 2, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '12.6g', 's2d-0', 3, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '12.6g', 's2d-0', 4, 12.6, 7.6);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Komponen dapat disiapkan sebelumnya.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Nasi (2 sdm (21g)): kukus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Ayam (21.0g): kukus/tumis.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Wortel (0.75 potong (13g)): kukus/tumis.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Brokoli (12.6g): kukus/tumis.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Telur (0.25 butir (13g)): panggang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Satukan semua bahan. Tekstur akhir: Lunak, mudah dikunyah.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 8, 'Sajikan: Segitiga/bola pipih.', '');
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-11-01', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-11-01', 0, 0, 0, 0,
        94.0, 59.0, 84.0, 28.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi merah, Ikan nila kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi merah, Ikan nila kukus', 'breakfast', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        306.1, 8.1, 28.9, 10.5, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR013', '1.5 sdm (15g)', 'karbo', 1, 15.3, 30.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.5 sdm (15g)', 'karbo', 2, 15.1, 30.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1 potong (33g)', 'karbo', 3, 32.9, 36.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.25 potong (32g)', 'karbo', 4, 31.7, 34.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR206', '1.5 potong (43g)', 'protein', 1, 42.7, 34.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR048', '1.5 potong (46g)', 'protein', 2, 45.7, 36.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR012', '1.5 potong (45g)', 'protein', 3, 44.9, 36.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.25 potong (50g)', 'protein', 4, 49.5, 49.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 2, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 3, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '1.75 genggam (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.75 batang (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.25 potong (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur semua bumbu, lumuri $Protein rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (1.5 sdm (15g)) (≈ 2 sdm nasi/bubur matang) bersama bawang merah hingga lunak. Dapat dibuat bubur/nasi lembek', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (1.5 potong (43g)) bersama jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak tanpa penutup, jangan lebih dari 5 menit agar tidak berbau dan getir.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tumis $Sayur (1.75 genggam (18g)) bersama bawang merah hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.61 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '0.43 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar kukus, Sup daging ayam)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar kukus, Sup daging ayam', 'lunch', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        356.6, 5.6, 34.8, 11.4, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.5 potong (46g)', 'karbo', 1, 46.5, 51.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2 potong (57g)', 'karbo', 2, 56.7, 62.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.5 sdm (15g)', 'karbo', 3, 15.1, 30.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.25 potong (32g)', 'karbo', 4, 31.7, 34.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '31.9g', 'protein', 1, 31.9, 23.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR024', '1 potong (33g)', 'protein', 2, 33.2, 24.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1 potong (29g)', 'protein', 3, 29.0, 23.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '1 potong (33g)', 'protein', 4, 32.8, 26.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 2, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 3, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR038', '1.75 genggam (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR202', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '1.75 genggam (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur bumbu, lumuri $Protein. Diamkan 15 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (1.5 potong (46g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Rebus $Protein (31.9g) bersama bawang merah, daun bawang hingga lunak. Cocok dicincang/disuwir', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Pakai daun muda saja, masak singkat maksimal 3 menit - terlalu lama membuat pahit.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Rebus $Sayur (1.75 genggam (18g)) bersama bawang merah hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.14 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1.28 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Daun bawang', '0.64 g (acuan: 1 sdt cincang per 100 g bahan)');
    -- Resep Sesi: dinner (Kentang rebus, Tahu tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Kentang rebus, Tahu tumis', 'dinner', 'lunak (tim)', '40 menit', 'Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        270.9, 3.3, 28.8, 7.9, false, 'https://images.unsplash.com/photo-1567620905732-2d1ec7ab7445'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR013', '2 potong (63g)', 'karbo', 1, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '1.5 potong (41g)', 'karbo', 2, 41.3, 45.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1 sdm (11g)', 'karbo', 3, 11.0, 22.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.25 potong (34g)', 'karbo', 4, 33.9, 37.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.25 potong (15g)', 'protein', 1, 14.9, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP077', '0.25 potong (8g)', 'protein', 2, 7.8, 7.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR053', '0.25 potong (10g)', 'protein', 3, 9.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR012', '0.25 potong (8g)', 'protein', 4, 8.5, 6.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 2, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 3, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR071', '0.75 potong (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '1.75 genggam (18g)', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.25 potong (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. Rebus $Karbo (2 potong (63g)) bersama kunyit hingga lunak. Cocok untuk puree', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Tumis $Protein (0.25 potong (15g)) bersama bawang merah, kunyit hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. PRA-OLAH $Sayur: Rebus air mendidih 10-15 menit TANPA penutup, buang air rebusan pertama (membuang rasa pahit dan senyawa sianida), baru diolah.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Kukus $Sayur (0.75 potong (18g)) tanpa bumbu tambahan hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.63 g (acuan: 1 iris tipis per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.6 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Selingan: morning_snack (Rainbow Fruit Yogurt Cup)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Rainbow Fruit Yogurt Cup', 'morning_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'']',
        26.4, 1.1, 0.6, 4.4, false, 'https://images.unsplash.com/photo-1488477181946-6428a0291777'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR200', '23.2g', 's1a-0', 1, 23.2, 23.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER073', '0.25 potong (12g)', 's1b-0', 1, 11.6, 11.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '0.25 buah (12g)', 's1b-0', 2, 11.9, 11.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '9.4g', 's1b-0', 3, 9.4, 9.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '0.25 buah (11g)', 's1b-0', 4, 10.9, 10.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER054', '0.25 potong (12g)', 's1c-0', 1, 11.6, 11.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER200', '8.7g', 's1d-0', 1, 8.7, 8.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER201', '10.6g', 's1d-0', 2, 10.6, 10.6);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Potong buah mendekati waktu makan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Yogurt plain (23.2g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Pepaya (0.25 potong (12g)): cuci -> potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Mangga (0.25 potong (12g)): cuci -> potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Melon (8.7g): cuci -> potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Satukan semua bahan. Tekstur akhir: Lunak, potongan kecil.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Sajikan: Cup bening berlapis.', '');
    -- Resep Selingan: afternoon_snack (Bola Ubi Ungu Kacang Merah)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Bola Ubi Ungu Kacang Merah', 'afternoon_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        69.5, 2.5, 1.1, 12.9, false, 'https://images.unsplash.com/photo-1509440159596-0249088772ff'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR200', '1 potong (28g)', 's2a-0', 1, 28.1, 30.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '0.75 potong (22g)', 's2a-0', 2, 22.1, 24.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '0.75 potong (21g)', 's2a-0', 3, 21.3, 23.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1 potong (31g)', 's2a-0', 4, 31.2, 34.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR026', '0.5 sdm (8g)', 's2b-0', 1, 8.0, 16.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR014', '0.5 sdm (8g)', 's2b-0', 2, 7.9, 15.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR032', '2.5 sdm (26g)', 's2b-0', 3, 25.8, 51.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '0.5 sdm (8g)', 's2c-0', 1, 8.0, 8.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Dapat disiapkan dalam batch kecil.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Ubi ungu (1 potong (28g)): kukus hingga lunak.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Kacang merah matang (0.5 sdm (8g)): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Santan (0.5 sdm (8g)): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Satukan semua bahan. Tekstur akhir: Lembut, mudah hancur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Sajikan: Bola pipih/oval.', '');

    -- ----------------------------------------------------
    -- HARI 5 (2026-11-02)
    -- ----------------------------------------------------
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('0c4b4722-a02d-46d4-8d25-d420ba2b7f89', '2026-11-02', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('88e88505-c619-4e95-9e7a-7749d9539468', '2026-11-02', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '88e88505-c619-4e95-9e7a-7749d9539468', '2026-11-02', 0, 0, 0, 0,
        27.0, 23.0, 64.0, 42.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi merah, Telur ayam ras kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi merah, Telur ayam ras kukus', 'breakfast', 'lunak (tim)', '40 menit', 'Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.27 g dan gula maksimal 0.1 g untuk sesi makan ini.',
        328.1, 8.6, 27.4, 15.3, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR013', '2.25 sdm (23g)', 'karbo', 1, 23.0, 45.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2.25 sdm (23g)', 'karbo', 2, 22.7, 45.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1.75 potong (50g)', 'karbo', 3, 49.5, 54.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2 potong (48g)', 'karbo', 4, 47.6, 52.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '1.25 butir (68g)', 'protein', 1, 68.4, 51.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '46.6g', 'protein', 2, 46.6, 35.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR053', '1.75 potong (50g)', 'protein', 3, 49.9, 39.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.75 potong (74g)', 'protein', 4, 74.2, 74.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 2, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 3, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR141', '1 genggam (28g)', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '27.5g', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR207', '1.75 sdm (28g)', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '27.5g', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. Rebus $Karbo (2.25 sdm (23g)) (≈ 3 sdm nasi/bubur matang) bersama bawang putih, bawang merah hingga lunak. Dimasak jadi bubur dengan kaldu', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Protein (1.25 butir (68g)) bersama bawang putih, bawang merah hingga lunak. Cocok untuk tekstur lembut', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. PRA-OLAH $Sayur: Rebus air mendidih 1-2 menit tanpa penutup lalu tiriskan, mengurangi rasa pahit. Sajikan segera; jangan disimpan atau dipanaskan ulang (nitrat berubah jadi nitrit, risiko methaemoglobinaemia).', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Tumis $Sayur (1 genggam (28g)) bersama bawang putih, bawang merah hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '0.46 g (acuan: 0.5 siung per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.92 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar kukus, Daging Ayam tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar kukus, Daging Ayam tumis', 'lunch', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt jeruk nipis, 1 siung bawang putih, 1/4 ruas kunyit, 1 siung bawang merah, sejumput garam. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.07 g lagi (dari jatah 0.27 g) dan gula maksimal 0.1 g untuk sesi makan ini.',
        360.9, 7.9, 31.2, 15.4, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2.25 potong (70g)', 'karbo', 1, 69.7, 76.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2.75 potong (85g)', 'karbo', 2, 84.9, 93.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2.25 sdm (23g)', 'karbo', 3, 22.7, 45.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2 potong (48g)', 'karbo', 4, 47.5, 52.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '47.9g', 'protein', 1, 47.9, 35.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '1.25 butir (70g)', 'protein', 2, 70.3, 52.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR024', '1.75 potong (50g)', 'protein', 3, 49.8, 37.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1.5 potong (44g)', 'protein', 4, 43.6, 34.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 2, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 3, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '27.5g', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '2.75 batang (28g)', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '27.5g', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '27.5g', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt jeruk nipis, 1 siung bawang putih, 1/4 ruas kunyit, 1 siung bawang merah, sejumput garam. Haluskan bumbu, lumuri $Protein. Diamkan 20 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (2.25 potong (70g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Tumis $Protein (47.9g) bersama bawang putih, bawang merah, kunyit hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak tanpa penutup maksimal 3-4 menit; terlalu lama membuat bau dan getir.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Rebus $Sayur (27.5g) bersama bawang putih, bawang merah hingga lunak. Jangan terlalu lama', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Garam', 'sejumput kecil');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.21 g (acuan: 1 potong kecil per 100 g bahan)');
    -- Resep Sesi: dinner (Kentang rebus, Ikan cakalang kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Kentang rebus, Ikan cakalang kukus', 'dinner', 'lunak (tim)', '45 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/2 ruas jahe parut, 1 siung bawang putih, 1 siung bawang merah halus. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.27 g dan gula maksimal 0.1 g untuk sesi makan ini.',
        250.4, 6.5, 21.6, 12.6, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR013', '3.25 potong (94g)', 'karbo', 1, 94.5, 103.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2 potong (62g)', 'karbo', 2, 61.9, 68.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.75 sdm (16g)', 'karbo', 3, 16.5, 33.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.75 potong (51g)', 'karbo', 4, 50.8, 55.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR019', '1 potong (28g)', 'protein', 1, 27.8, 22.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR012', '1 potong (29g)', 'protein', 2, 28.7, 22.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR048', '1 potong (29g)', 'protein', 3, 29.1, 23.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR031', '27.7g', 'protein', 4, 27.7, 20.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 2, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 3, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '27.5g', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '27.5g', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '27.5g', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR141', '1 genggam (28g)', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/2 ruas jahe parut, 1 siung bawang putih, 1 siung bawang merah halus. Campur bumbu, lumuri rata. Diamkan 15 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Karbo (3.25 potong (94g)) bersama bawang putih, kunyit hingga lunak. Cocok untuk puree', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (1 potong (28g)) bersama bawang putih, jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Rebus $Sayur (27.5g) bersama bawang putih, bawang merah hingga lunak. Jangan terlalu lama agar tidak lembek.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/2 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.94 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Selingan: morning_snack (Puding Chia Mangga Yogurt)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Puding Chia Mangga Yogurt', 'morning_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 82 g matang (50% kapasitas lambung).'']',
        59.3, 2.4, 2.5, 7.0, false, 'https://images.unsplash.com/photo-1488477181946-6428a0291777'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR200', '33.9g', 's1a-0', 1, 33.9, 33.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER054', '0.75 potong (27g)', 's1b-0', 1, 27.1, 27.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER073', '0.5 potong (31g)', 's1b-0', 2, 30.6, 30.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '0.75 buah (31g)', 's1b-0', 3, 31.3, 31.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '0.5 buah (29g)', 's1b-0', 4, 28.8, 28.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR200', '4.0g', 's1c-0', 1, 4.0, 8.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR032', '1 sdm (10g)', 's1c-0', 2, 9.7, 19.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR014', '0.25 sdm (3g)', 's1c-0', 3, 3.0, 5.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR006', '13.5g', 's1d-0', 1, 13.5, 13.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Chia wajib direndam air sebelumnya, atau adonan didiamkan di kulkas.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Yogurt plain (33.9g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Mangga (0.75 potong (27g)): potong -> haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Biji chia (4.0g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Susu (13.5g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Satukan semua bahan. Tekstur akhir: Lembut, gel.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Sajikan: Cup berlapis.', '');
    -- Resep Selingan: afternoon_snack (Bola Nasi Cakalang Jagung Pelangi)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Bola Nasi Cakalang Jagung Pelangi', 'afternoon_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 82 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        131.1, 8.0, 1.9, 20.7, false, 'https://images.unsplash.com/photo-1509440159596-0249088772ff'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2 sdm (20g)', 's2a-0', 1, 20.2, 40.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR019', '0.75 potong (20g)', 's2b-0', 1, 20.2, 16.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR202', '12.1g', 's2c-0', 1, 12.1, 7.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '1.25 genggam (12g)', 's2c-0', 2, 12.1, 7.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '12.1g', 's2c-0', 3, 12.1, 7.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.25 batang (12g)', 's2c-0', 4, 12.1, 7.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '0.5 potong (8g)', 's2d-0', 1, 8.1, 4.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR154', '8.1g', 's2d-0', 2, 8.1, 4.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR161', '0.25 buah (8g)', 's2d-0', 3, 8.1, 4.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR008', '0.5 genggam (8g)', 's2d-0', 4, 8.1, 4.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '8.1g', 's2e-0', 1, 8.1, 4.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '8.1g', 's2e-0', 2, 8.1, 4.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '0.25 butir (12g)', 's2f-0', 1, 12.1, 9.1);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Nasi dan topping dicampur lalu dibentuk bola-bola.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Nasi (2 sdm (20g)): kukus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Ikan cakalang (0.75 potong (20g)): tumis.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Jagung (12.1g): kukus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Wortel (0.5 potong (8g)): kukus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Brokoli (8.1g): kukus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Telur (0.25 butir (12g)): panggang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 8, 'Satukan semua bahan. Tekstur akhir: Lunak, mudah dikunyah.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 9, 'Sajikan: Bola pipih warna-warni.', '');
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-11-02', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-11-02', 0, 0, 0, 0,
        94.0, 59.0, 84.0, 28.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi merah, Daging Ayam kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi merah, Daging Ayam kukus', 'breakfast', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        383.2, 7.9, 37.3, 9.9, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR013', '1.5 sdm (15g)', 'karbo', 1, 15.3, 30.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.5 sdm (15g)', 'karbo', 2, 15.1, 30.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1 potong (33g)', 'karbo', 3, 32.9, 36.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.25 potong (32g)', 'karbo', 4, 31.7, 34.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '45.6g', 'protein', 1, 45.6, 34.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR024', '1.5 potong (47g)', 'protein', 2, 47.4, 35.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1.5 potong (42g)', 'protein', 3, 41.5, 33.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '1.5 potong (47g)', 'protein', 4, 46.9, 37.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 2, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 3, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR141', '0.75 genggam (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR207', '1.25 sdm (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur bumbu, lumuri $Protein. Diamkan 15 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Karbo (1.5 sdm (15g)) (≈ 2 sdm nasi/bubur matang) bersama bawang merah hingga lunak. Dimasak jadi bubur dengan kaldu', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (45.6g) bersama bawang merah, jahe hingga lunak. Cocok untuk MPASI', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Rebus air mendidih 1-2 menit tanpa penutup lalu tiriskan, mengurangi rasa pahit. Sajikan segera; jangan disimpan atau dipanaskan ulang (nitrat berubah jadi nitrit, risiko methaemoglobinaemia).', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tumis $Sayur (0.75 genggam (18g)) bersama bawang merah hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.61 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '0.46 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar kukus, Ikan lele kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar kukus, Ikan lele kukus', 'lunch', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        303.6, 4.8, 29.4, 10.3, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.5 potong (46g)', 'karbo', 1, 46.5, 51.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2 potong (57g)', 'karbo', 2, 56.7, 62.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.5 sdm (15g)', 'karbo', 3, 15.1, 30.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.25 potong (32g)', 'karbo', 4, 31.7, 34.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '1 potong (30g)', 'protein', 1, 29.9, 23.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR206', '1 potong (26g)', 'protein', 2, 26.5, 21.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1 potong (26g)', 'protein', 3, 26.5, 21.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.25 potong (49g)', 'protein', 4, 48.6, 48.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 2, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 3, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.75 batang (18g)', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur semua bumbu, lumuri $Protein rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (1.5 potong (46g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (1 potong (30g)) bersama jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak tanpa penutup maksimal 3-4 menit; terlalu lama membuat bau dan getir.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tumis $Sayur (18.3g) bersama bawang merah hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.14 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '0.3 g (acuan: 1 iris tipis per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.73 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Sesi: dinner (Kentang kukus, Tempe kedelai murni tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Kentang kukus, Tempe kedelai murni tumis', 'dinner', 'lunak (tim)', '35 menit', 'Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        287.0, 3.9, 29.2, 9.2, false, 'https://images.unsplash.com/photo-1567620905732-2d1ec7ab7445'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR013', '2 potong (63g)', 'karbo', 1, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '1.5 potong (41g)', 'karbo', 2, 41.3, 45.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1 sdm (11g)', 'karbo', 3, 11.0, 22.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.25 potong (34g)', 'karbo', 4, 33.9, 37.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP077', '0.5 potong (15g)', 'protein', 1, 14.9, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.75 potong (28g)', 'protein', 2, 28.4, 28.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR031', '15.7g', 'protein', 3, 15.7, 11.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR053', '0.5 potong (18g)', 'protein', 4, 18.2, 14.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 2, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 3, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '18.3g', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR141', '0.75 genggam (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. Kukus $Karbo (2 potong (63g)) bersama bawang merah hingga lunak. Bisa dihaluskan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Tumis $Protein (0.5 potong (15g)) bersama bawang merah, kunyit hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Rebus $Sayur (18.3g) bersama bawang merah hingga lunak. Jangan terlalu lama agar tidak lembek.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '2.52 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.15 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Selingan: morning_snack (Bubur Apel Kayu Manis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Bubur Apel Kayu Manis', 'morning_snack', 'lunak (tim)', '20 menit', '[''Memakai resep kelompok umur 6-8 (lebih muda dari anak) karena semua resep kelompok umur ini sudah terpakai dalam 3 hari terakhir.'', ''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'']',
        31.4, 0.3, 0.2, 7.0, false, 'https://images.unsplash.com/photo-1541518763669-27fef04b14ea'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '55.0g', 's1a-0', 1, 55.0, 55.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '1.25 buah (64g)', 's1a-0', 2, 64.0, 64.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER073', '1.25 potong (68g)', 's1a-0', 3, 68.2, 68.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '1.5 buah (70g)', 's1a-0', 4, 69.7, 69.7);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Apel dapat dikukus sebelumnya.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Apel (55.0g): rebus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Kayu manis batang (1 potong kecil): rebus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Satukan semua bahan. Tekstur akhir: Puree/bubur halus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Sajikan: Mangkuk kecil.', '');
    -- Resep Selingan: afternoon_snack (Bubur Ubi Ungu Pisang)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Bubur Ubi Ungu Pisang', 'afternoon_snack', 'lunak (tim)', '20 menit', '[''Memakai resep kelompok umur 6-8 (lebih muda dari anak) karena semua resep kelompok umur ini sudah terpakai dalam 3 hari terakhir.'', ''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        64.1, 0.8, 0.2, 15.4, false, 'https://images.unsplash.com/photo-1541518763669-27fef04b14ea'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR200', '1.25 potong (34g)', 's2a-0', 1, 34.4, 37.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1 potong (27g)', 's2a-0', 2, 27.1, 29.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1 potong (26g)', 's2a-0', 3, 26.1, 28.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.25 potong (38g)', 's2a-0', 4, 38.2, 42.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER087', '0.25 buah (17g)', 's2b-0', 1, 17.2, 17.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '1 buah (45g)', 's2b-0', 2, 44.6, 44.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '1 buah (48g)', 's2b-0', 3, 48.5, 48.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '38.3g', 's2b-0', 4, 38.3, 38.3);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Ubi dapat dikukus sebelumnya.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Ubi ungu (1.25 potong (34g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Pisang (0.25 buah (17g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Air (hingga konsistensi yang diinginkan): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Satukan semua bahan. Tekstur akhir: Lumat lembut.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Sajikan: Puree ungu.', '');

    -- ----------------------------------------------------
    -- HARI 6 (2026-11-03)
    -- ----------------------------------------------------
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('0c4b4722-a02d-46d4-8d25-d420ba2b7f89', '2026-11-03', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('88e88505-c619-4e95-9e7a-7749d9539468', '2026-11-03', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '88e88505-c619-4e95-9e7a-7749d9539468', '2026-11-03', 0, 0, 0, 0,
        27.0, 23.0, 64.0, 42.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi merah, Ikan nila kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi merah, Ikan nila kukus', 'breakfast', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/2 ruas kunyit parut, 1 siung bawang putih halus, sejumput garam (opsional, >24bln). Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.07 g lagi (dari jatah 0.27 g) dan gula maksimal 0.1 g untuk sesi makan ini.',
        277.4, 9.7, 22.2, 15.2, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR013', '2.25 sdm (23g)', 'karbo', 1, 23.0, 45.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2.25 sdm (23g)', 'karbo', 2, 22.7, 45.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1.75 potong (50g)', 'karbo', 3, 49.5, 54.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2 potong (48g)', 'karbo', 4, 47.6, 52.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR206', '1.5 potong (48g)', 'protein', 1, 47.9, 38.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR048', '1.75 potong (51g)', 'protein', 2, 51.2, 41.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR012', '1.75 potong (50g)', 'protein', 3, 50.4, 40.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.75 potong (74g)', 'protein', 4, 74.2, 74.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 2, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 3, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 4, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '27.5g', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '27.5g', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '27.5g', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '27.5g', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/2 ruas kunyit parut, 1 siung bawang putih halus, sejumput garam (opsional, >24bln). Campur bumbu, lumuri $Protein. Diamkan 15 menit. Tumis, kukus, atau panggang. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (2.25 sdm (23g)) (≈ 3 sdm nasi/bubur matang) bersama bawang putih, bawang merah hingga lunak. Dapat dibuat bubur/nasi lembek', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (1.5 potong (48g)) bersama bawang putih, jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak singkat tanpa penutup (maksimal 3 menit) agar warna tetap hijau dan tidak pahit. Sajikan segera; jangan disimpan atau dipanaskan ulang (nitrat berubah jadi nitrit, risiko methaemoglobinaemia).', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Rebus $Sayur (27.5g) bersama bawang putih, bawang merah hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/2 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Garam', 'sejumput kecil');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.92 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '0.48 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar kukus, Sup daging ayam)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar kukus, Sup daging ayam', 'lunch', 'lunak (tim)', '45 menit', 'Marinasi: 1 sdt jeruk nipis, 1 siung bawang putih, 1/4 ruas kunyit, 1 siung bawang merah, sejumput garam. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.07 g lagi (dari jatah 0.27 g) dan gula maksimal 0.1 g untuk sesi makan ini.',
        357.9, 7.5, 31.2, 15.7, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2.25 potong (70g)', 'karbo', 1, 69.7, 76.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2.75 potong (85g)', 'karbo', 2, 84.9, 93.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2.25 sdm (23g)', 'karbo', 3, 22.7, 45.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2 potong (48g)', 'karbo', 4, 47.5, 52.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '47.9g', 'protein', 1, 47.9, 35.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '1.25 butir (70g)', 'protein', 2, 70.3, 52.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR024', '1.75 potong (50g)', 'protein', 3, 49.8, 37.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1.5 potong (44g)', 'protein', 4, 43.6, 34.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 2, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 3, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 4, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.75 potong (28g)', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR154', '27.5g', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR161', '0.5 buah (28g)', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR008', '1.5 genggam (28g)', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt jeruk nipis, 1 siung bawang putih, 1/4 ruas kunyit, 1 siung bawang merah, sejumput garam. Haluskan bumbu, lumuri $Protein. Diamkan 20 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (2.25 potong (70g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Rebus $Protein (47.9g) bersama bawang putih, bawang merah, daun bawang hingga lunak. Cocok dicincang/disuwir', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Rebus $Sayur (1.75 potong (28g)) bersama bawang putih, bawang merah hingga lunak. Cocok untuk puree', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Garam', 'sejumput kecil');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.21 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Daun bawang', '0.96 g (acuan: 1 sdt cincang per 100 g bahan)');
    -- Resep Sesi: dinner (Kentang kukus, Telur ayam ras tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Kentang kukus, Telur ayam ras tumis', 'dinner', 'lunak (tim)', '35 menit', 'Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.27 g dan gula maksimal 0.1 g untuk sesi makan ini.',
        262.2, 5.3, 24.1, 12.0, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR013', '3.25 potong (94g)', 'karbo', 1, 94.5, 103.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2 potong (62g)', 'karbo', 2, 61.9, 68.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.75 sdm (16g)', 'karbo', 3, 16.5, 33.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.75 potong (51g)', 'karbo', 4, 50.8, 55.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '0.5 butir (30g)', 'protein', 1, 29.7, 22.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '20.2g', 'protein', 2, 20.2, 15.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR053', '0.75 potong (22g)', 'protein', 3, 21.7, 17.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.75 potong (34g)', 'protein', 4, 33.8, 33.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 2, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 3, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 4, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR211', '27.5g', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '27.5g', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '2.75 batang (28g)', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '27.5g', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. Kukus $Karbo (3.25 potong (94g)) bersama bawang putih, bawang merah hingga lunak. Bisa dihaluskan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Tumis $Protein (0.5 butir (30g)) bersama bawang putih, bawang merah hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Sayur (27.5g) bersama bawang putih hingga lunak. Kukus singkat agar zat gizi tidak banyak hilang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1.89 g (acuan: 0.5 siung per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '3.78 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Selingan: morning_snack (Mini Pancake Pisang)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Mini Pancake Pisang', 'morning_snack', 'lunak (tim)', '20 menit', '[''Memakai resep kelompok umur 9-11 (lebih muda dari anak) karena semua resep kelompok umur ini sudah terpakai dalam 3 hari terakhir.'', ''Porsi disesuaikan ke 82 g matang (50% kapasitas lambung).'']',
        183.3, 5.7, 5.6, 28.0, false, 'https://images.unsplash.com/photo-1509440159596-0249088772ff'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER087', '0.75 buah (38g)', 's1a-0', 1, 37.9, 37.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '2 buah (98g)', 's1a-0', 2, 98.2, 98.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '2.25 buah (107g)', 's1a-0', 3, 107.0, 107.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '84.4g', 's1a-0', 4, 84.4, 84.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '0.5 butir (32g)', 's1b-0', 1, 31.6, 23.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AP001', '2 sdm (19g)', 's1c-0', 1, 18.9, 18.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '0.5 sdm (2g)', 's1d-0', 1, 2.0, 2.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '0.0g', 's1d-0', 2, NULL, NULL);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Bisa dibuat batch kecil.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Pisang (0.75 buah (38g)): campur -> panggang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Telur (0.5 butir (32g)): campur -> panggang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Tepung beras (2 sdm (19g)): campur -> panggang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Baking powder (0.5 sdt): siapkan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Minyak (0.5 sdm (2g)): siapkan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Satukan semua bahan. Tekstur akhir: Lunak, moist.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 8, 'Sajikan: Stik memanjang.', '');
    -- Resep Selingan: afternoon_snack (Bubur Ubi Ungu Pisang)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Bubur Ubi Ungu Pisang', 'afternoon_snack', 'lunak (tim)', '20 menit', '[''Memakai resep kelompok umur 6-8 (lebih muda dari anak) karena semua resep kelompok umur ini sudah terpakai dalam 3 hari terakhir.'', ''Porsi disesuaikan ke 82 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        96.3, 1.3, 0.5, 23.1, false, 'https://images.unsplash.com/photo-1541518763669-27fef04b14ea'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR200', '1.75 potong (52g)', 's2a-0', 1, 51.6, 56.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1.25 potong (41g)', 's2a-0', 2, 40.7, 44.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.5 potong (39g)', 's2a-0', 3, 39.1, 43.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2 potong (57g)', 's2a-0', 4, 57.4, 63.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER087', '0.5 buah (26g)', 's2b-0', 1, 25.8, 25.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '1.25 buah (67g)', 's2b-0', 2, 66.9, 66.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '1.5 buah (73g)', 's2b-0', 3, 72.8, 72.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '57.5g', 's2b-0', 4, 57.5, 57.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Ubi dapat dikukus sebelumnya.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Ubi ungu (1.75 potong (52g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Pisang (0.5 buah (26g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Air (hingga konsistensi yang diinginkan): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Satukan semua bahan. Tekstur akhir: Lumat lembut.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Sajikan: Puree ungu.', '');
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-11-03', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-11-03', 0, 0, 0, 0,
        94.0, 59.0, 84.0, 28.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi merah, Ikan nila kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi merah, Ikan nila kukus', 'breakfast', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        302.9, 8.2, 28.7, 10.1, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR013', '1.5 sdm (15g)', 'karbo', 1, 15.3, 30.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.5 sdm (15g)', 'karbo', 2, 15.1, 30.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1 potong (33g)', 'karbo', 3, 32.9, 36.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.25 potong (32g)', 'karbo', 4, 31.7, 34.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR206', '1.5 potong (43g)', 'protein', 1, 42.7, 34.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR048', '1.5 potong (46g)', 'protein', 2, 45.7, 36.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR012', '1.5 potong (45g)', 'protein', 3, 44.9, 36.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.25 potong (50g)', 'protein', 4, 49.5, 49.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 2, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 3, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '18.3g', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur semua bumbu, lumuri $Protein rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (1.5 sdm (15g)) (≈ 2 sdm nasi/bubur matang) bersama bawang merah hingga lunak. Dapat dibuat bubur/nasi lembek', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (1.5 potong (43g)) bersama jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak singkat tanpa penutup (maksimal 3 menit) agar warna tetap hijau dan tidak pahit. Sajikan segera; jangan disimpan atau dipanaskan ulang (nitrat berubah jadi nitrit, risiko methaemoglobinaemia).', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tumis $Sayur (18.3g) bersama bawang merah hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '0.61 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '0.43 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar kukus, Daging Ayam tumis)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar kukus, Daging Ayam tumis', 'lunch', 'lunak (tim)', '45 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        348.4, 5.0, 34.6, 10.5, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.5 potong (46g)', 'karbo', 1, 46.5, 51.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '2 potong (57g)', 'karbo', 2, 56.7, 62.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.5 sdm (15g)', 'karbo', 3, 15.1, 30.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.25 potong (32g)', 'karbo', 4, 31.7, 34.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '31.9g', 'protein', 1, 31.9, 23.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR024', '1 potong (33g)', 'protein', 2, 33.2, 24.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1 potong (29g)', 'protein', 3, 29.0, 23.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '1 potong (33g)', 'protein', 4, 32.8, 26.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 2, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 3, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.25 potong (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR154', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR161', '0.25 buah (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR008', '1 genggam (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur bumbu, lumuri $Protein. Diamkan 15 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (1.5 potong (46g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Tumis $Protein (31.9g) bersama bawang merah, kunyit hingga lunak. Gunakan sedikit minyak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Kukus $Sayur (1.25 potong (18g)) tanpa bumbu tambahan hingga lunak. Bisa dihaluskan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.14 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1.28 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Sesi: dinner (Kentang tumis, Ikan bawal kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Kentang tumis, Ikan bawal kukus', 'dinner', 'lunak (tim)', '45 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        273.7, 4.4, 28.4, 7.9, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR013', '2 potong (63g)', 'karbo', 1, 63.0, 69.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '1.5 potong (41g)', 'karbo', 2, 41.3, 45.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1 sdm (11g)', 'karbo', 3, 11.0, 22.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.25 potong (34g)', 'karbo', 4, 33.9, 37.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR012', '0.5 potong (19g)', 'protein', 1, 18.6, 14.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR202', '0.5 potong (16g)', 'protein', 2, 16.5, 13.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR206', '0.5 potong (18g)', 'protein', 3, 17.7, 14.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '0.75 potong (32g)', 'protein', 4, 32.4, 32.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 2, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 3, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR211', '18.3g', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.75 batang (18g)', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Campur bumbu, lumuri rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Tumis $Karbo (2 potong (63g)) bersama bawang merah hingga lunak.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (0.5 potong (19g)) bersama jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Kukus $Sayur (18.3g) tanpa bumbu tambahan hingga lunak. Kukus singkat agar zat gizi tidak banyak hilang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '2.52 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.19 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Selingan: morning_snack (Bubur Pisang Labu)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Bubur Pisang Labu', 'morning_snack', 'lunak (tim)', '20 menit', '[''Memakai resep kelompok umur 6-8 (lebih muda dari anak) karena semua resep kelompok umur ini sudah terpakai dalam 3 hari terakhir.'', ''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'']',
        62.3, 1.1, 1.3, 12.8, false, 'https://images.unsplash.com/photo-1541518763669-27fef04b14ea'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER087', '0.5 buah (28g)', 's1a-0', 1, 27.5, 27.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '1.5 buah (71g)', 's1a-0', 2, 71.3, 71.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '1.5 buah (78g)', 's1a-0', 3, 77.6, 77.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '61.3g', 's1a-0', 4, 61.3, 61.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR200', '27.5g', 's1b-0', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.75 potong (28g)', 's1b-0', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '2.75 batang (28g)', 's1b-0', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '27.5g', 's1b-0', 4, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '0.75 sdm (11g)', 's1c-0', 1, 11.0, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Labu dapat dikukus sebelumnya.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Pisang (0.5 buah (28g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Labu kuning (27.5g): kukus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Santan (0.75 sdm (11g)): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Satukan semua bahan. Tekstur akhir: Bubur kental halus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Sajikan: Mangkuk kecil.', '');
    -- Resep Selingan: afternoon_snack (Stik Kentang Ayam Wortel)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Stik Kentang Ayam Wortel', 'afternoon_snack', 'lunak (tim)', '20 menit', '[''Memakai resep kelompok umur 9-11 (lebih muda dari anak) karena semua resep kelompok umur ini sudah terpakai dalam 3 hari terakhir.'', ''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        95.4, 4.1, 6.8, 4.9, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR013', '1 potong (28g)', 's2a-0', 1, 27.9, 30.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR031', '0.5 potong (18g)', 's2a-0', 2, 18.3, 20.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '0.5 potong (15g)', 's2a-0', 3, 15.0, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '0.25 potong (11g)', 's2a-0', 4, 10.6, 11.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '18.6g', 's2b-0', 1, 18.6, 13.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1 potong (14g)', 's2c-0', 1, 13.9, 8.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR154', '13.9g', 's2c-0', 2, 13.9, 8.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR161', '0.25 buah (14g)', 's2c-0', 3, 13.9, 8.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR008', '0.75 genggam (14g)', 's2c-0', 4, 13.9, 8.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '0.5 sdm (2g)', 's2d-0', 1, 2.0, 2.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '0.0g', 's2d-0', 2, NULL, NULL);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Dapat dibentuk sebelum dimasak.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Kentang (1 potong (28g)): kukus hingga lunak.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Ayam (18.6g): rebus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Wortel (1 potong (14g)): rebus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Minyak (0.5 sdm (2g)): panggang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Satukan semua bahan. Tekstur akhir: Lunak, mudah diremukkan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Sajikan: Stik pipih.', '');

    -- ----------------------------------------------------
    -- HARI 7 (2026-11-04)
    -- ----------------------------------------------------
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('0c4b4722-a02d-46d4-8d25-d420ba2b7f89', '2026-11-04', 'need_catatan_dokter') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('88e88505-c619-4e95-9e7a-7749d9539468', '2026-11-04', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '88e88505-c619-4e95-9e7a-7749d9539468', '2026-11-04', 0, 0, 0, 0,
        27.0, 23.0, 64.0, 42.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi jagung, Daging Ayam kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi jagung, Daging Ayam kukus', 'breakfast', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt jeruk nipis, 1 siung bawang putih, 1/4 ruas kunyit, 1 siung bawang merah, sejumput garam. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.07 g lagi (dari jatah 0.27 g) dan gula maksimal 0.1 g untuk sesi makan ini.',
        367.0, 9.2, 32.1, 15.8, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR005', '2 sdm (21g)', 'karbo', 1, 21.2, 42.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2.25 sdm (23g)', 'karbo', 2, 22.7, 45.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1.75 potong (50g)', 'karbo', 3, 49.5, 54.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2 potong (48g)', 'karbo', 4, 47.6, 52.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '52.7g', 'protein', 1, 52.7, 39.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '1.5 butir (77g)', 'protein', 2, 77.3, 58.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR024', '1.75 potong (55g)', 'protein', 3, 54.8, 41.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1.5 potong (48g)', 'protein', 4, 48.0, 38.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 2, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 3, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 4, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '2.75 genggam (28g)', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '27.5g', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '2.75 batang (28g)', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.75 potong (28g)', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt jeruk nipis, 1 siung bawang putih, 1/4 ruas kunyit, 1 siung bawang merah, sejumput garam. Haluskan bumbu, lumuri $Protein. Diamkan 20 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (2 sdm (21g)) (≈ 2.75 sdm nasi/bubur matang) bersama bawang putih hingga lunak. Sesuaikan tekstur dengan usia', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (52.7g) bersama bawang putih, bawang merah, jahe hingga lunak. Cocok untuk MPASI', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak tanpa penutup, jangan lebih dari 5 menit agar tidak berbau dan getir.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Kukus $Sayur (2.75 genggam (28g)) bersama bawang putih hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1 siung');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Garam', 'sejumput kecil');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '0.53 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar merah rebus, Sup telur ayam ras)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar merah rebus, Sup telur ayam ras', 'lunch', 'lunak (tim)', '40 menit', 'Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.27 g dan gula maksimal 0.1 g untuk sesi makan ini.',
        326.6, 8.0, 27.2, 17.5, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1.75 potong (49g)', 'karbo', 1, 49.4, 54.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2 potong (48g)', 'karbo', 2, 47.5, 52.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2.25 sdm (23g)', 'karbo', 3, 22.7, 45.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2.25 potong (70g)', 'karbo', 4, 69.7, 76.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '1.25 butir (63g)', 'protein', 1, 62.7, 47.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '42.7g', 'protein', 2, 42.7, 32.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR053', '1.5 potong (46g)', 'protein', 3, 45.7, 36.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.75 potong (71g)', 'protein', 4, 71.3, 71.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 2, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 3, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 4, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR038', '2.75 genggam (28g)', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR202', '27.5g', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '2.75 genggam (28g)', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '27.5g', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. Rebus $Karbo (1.75 potong (49g)) bersama kayu manis hingga lunak. Haluskan setelah empuk', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Protein (1.25 butir (63g)) bersama bawang putih hingga lunak. Masak hingga matang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. PRA-OLAH $Sayur: Pakai daun muda saja, masak singkat maksimal 3 menit - terlalu lama membuat pahit.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Kukus $Sayur (2.75 genggam (28g)) bersama bawang putih hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.15 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '1.25 g (acuan: 0.5 siung per 100 g bahan)');
    -- Resep Sesi: dinner (Singkong kukus, Tempe kedelai murni kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Singkong kukus, Tempe kedelai murni kukus', 'dinner', 'lunak (tim)', '40 menit', 'Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.27 g dan gula maksimal 0.1 g untuk sesi makan ini.',
        313.2, 9.4, 24.9, 20.6, false, 'https://images.unsplash.com/photo-1567620905732-2d1ec7ab7445'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '2 potong (48g)', 'karbo', 1, 47.6, 52.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1.75 potong (50g)', 'karbo', 2, 49.5, 54.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2.25 sdm (23g)', 'karbo', 3, 22.7, 45.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '2.25 potong (70g)', 'karbo', 4, 69.8, 76.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP077', '1.75 potong (46g)', 'protein', 1, 46.1, 46.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.75 potong (74g)', 'protein', 2, 74.2, 74.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR031', '48.7g', 'protein', 3, 48.7, 36.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR053', '2 potong (56g)', 'protein', 4, 56.4, 45.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '4.25 sdm (21g)', 'lemak', 1, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '4.25 sdm (21g)', 'lemak', 2, 21.3, 21.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '4.25 sdm (22g)', 'lemak', 3, 21.7, 21.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '4 sdm (59g)', 'lemak', 4, 59.4, 59.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR071', '1 potong (28g)', 'sayur', 1, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR044', '2.75 genggam (28g)', 'sayur', 2, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '27.5g', 'sayur', 3, 27.5, 16.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '1.75 potong (28g)', 'sayur', 4, 27.5, 16.5);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. Kukus $Karbo (2 potong (48g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Protein (1.75 potong (46g)) bersama bawang putih, kunyit hingga lunak. Sesuaikan tekstur', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. PRA-OLAH $Sayur: Rebus air mendidih 10-15 menit TANPA penutup, buang air rebusan pertama (membuang rasa pahit dan senyawa sianida), baru diolah.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Kukus $Sayur (1 potong (28g)) bersama bawang putih hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tambahkan $Lemak (4.25 sdm (21g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.14 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang putih', '0.92 g (acuan: 0.5 siung per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.46 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Selingan: morning_snack (Smoothie Bowl Naga Pisang Yogurt)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Smoothie Bowl Naga Pisang Yogurt', 'morning_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 82 g matang (50% kapasitas lambung).'']',
        71.4, 2.1, 2.3, 11.4, false, 'https://images.unsplash.com/photo-1488477181946-6428a0291777'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER012', '32.7g', 's1a-0', 1, 32.7, 32.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '1 buah (47g)', 's1a-0', 2, 47.4, 47.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '1 buah (52g)', 's1a-0', 3, 51.6, 51.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER200', '68.3g', 's1a-0', 4, 68.3, 68.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER087', '0.5 buah (20g)', 's1b-0', 1, 19.6, 19.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '43.7g', 's1b-0', 2, 43.7, 43.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR200', '26.2g', 's1c-0', 1, 26.2, 26.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR200', '2.0g', 's1d-0', 1, 2.0, 4.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR032', '0.5 sdm (5g)', 's1d-0', 2, 4.8, 9.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR014', '1.5g', 's1d-0', 3, 1.5, 3.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Sebaiknya dibuat segar. Chia wajib direndam air sampai mengembang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Buah naga (32.7g): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Pisang (0.5 buah (20g)): haluskan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Yogurt plain (26.2g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Biji chia (2.0g): rendam air.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Satukan semua bahan. Tekstur akhir: Kental, lembut.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Sajikan: Mangkuk pola warna.', '');
    -- Resep Selingan: afternoon_snack (Rainbow Onigiri Ayam Sayur)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Rainbow Onigiri Ayam Sayur', 'afternoon_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 82 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        165.8, 7.7, 7.2, 18.1, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '2 sdm (21g)', 's2a-0', 1, 21.0, 42.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '21.0g', 's2b-0', 1, 21.0, 15.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'HR002', '0.0g', 's2b-0', 2, NULL, NULL);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR166', '0.75 potong (13g)', 's2c-0', 1, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR154', '12.6g', 's2c-0', 2, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR161', '0.25 buah (13g)', 's2c-0', 3, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR008', '0.75 genggam (13g)', 's2c-0', 4, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '12.6g', 's2d-0', 1, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.25 batang (13g)', 's2d-0', 2, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR204', '12.6g', 's2d-0', 3, 12.6, 7.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '12.6g', 's2d-0', 4, 12.6, 7.6);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Komponen dapat disiapkan sebelumnya.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Nasi (2 sdm (21g)): kukus.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Ayam (21.0g): kukus/tumis.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Wortel (0.75 potong (13g)): kukus/tumis.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Brokoli (12.6g): kukus/tumis.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Telur (0.25 butir (13g)): panggang.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Satukan semua bahan. Tekstur akhir: Lunak, mudah dikunyah.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 8, 'Sajikan: Segitiga/bola pipih.', '');
    INSERT INTO child_menu_statuses (child_id, menu_date, status) VALUES ('61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-11-04', 'menu_created') ON CONFLICT (child_id, menu_date) DO UPDATE SET status = EXCLUDED.status;
    INSERT INTO child_nutrition_reports (
        child_id, report_date, calories, protein, fat, carbohydrate,
        target_calories, target_protein, target_fat, target_carbohydrate
    ) VALUES (
        '61fa1c7e-81f9-4960-b226-af43f57e8b62', '2026-11-04', 0, 0, 0, 0,
        94.0, 59.0, 84.0, 28.0
    ) RETURNING id INTO rep_id;
    -- Resep Sesi: breakfast (Nasi jagung, Ikan bandeng kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Nasi jagung, Ikan bandeng kukus', 'breakfast', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        311.1, 7.8, 29.8, 9.8, false, 'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR005', '1.5 sdm (14g)', 'karbo', 1, 14.1, 28.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.5 sdm (15g)', 'karbo', 2, 15.1, 30.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1 potong (33g)', 'karbo', 3, 32.9, 36.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.25 potong (32g)', 'karbo', 4, 31.7, 34.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1.5 potong (44g)', 'protein', 1, 44.2, 35.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR202', '1.5 potong (41g)', 'protein', 2, 41.3, 33.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '1.75 potong (50g)', 'protein', 3, 49.9, 40.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.25 potong (50g)', 'protein', 4, 49.5, 49.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 2, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 3, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR008', '1 genggam (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR209', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR206', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR161', '0.25 buah (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas jahe parut. Campur bumbu, lumuri rata. Diamkan 15 menit. Kukus atau tumis. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (1.5 sdm (14g)) (≈ 2 sdm nasi/bubur matang) tanpa bumbu tambahan hingga lunak. Sesuaikan tekstur dengan usia', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (1.5 potong (44g)) bersama jahe, kunyit hingga lunak. Pastikan duri dibuang', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Masak singkat tanpa penutup (maksimal 3 menit) agar warna tetap hijau dan tidak pahit. Sajikan segera; jangan disimpan atau dipanaskan ulang (nitrat berubah jadi nitrit, risiko methaemoglobinaemia).', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Kukus $Sayur (1 genggam (18g)) tanpa bumbu tambahan hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '0.44 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: lunch (Ubi jalar merah kukus, Daging Ayam kukus)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Ubi jalar merah kukus, Daging Ayam kukus', 'lunch', 'lunak (tim)', '50 menit', 'Marinasi: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        365.9, 6.9, 36.5, 10.1, false, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1 potong (33g)', 'karbo', 1, 33.0, 36.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.25 potong (32g)', 'karbo', 2, 31.7, 34.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.5 sdm (15g)', 'karbo', 3, 15.2, 30.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.5 potong (46g)', 'karbo', 4, 46.5, 51.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR005', '41.8g', 'protein', 1, 41.8, 31.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR024', '1.5 potong (44g)', 'protein', 2, 43.5, 32.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR203', '1.25 potong (38g)', 'protein', 3, 38.0, 30.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR205', '1.5 potong (43g)', 'protein', 4, 43.0, 34.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 2, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 3, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR113', '18.3g', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR141', '0.75 genggam (18g)', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR207', '1.25 sdm (18g)', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. PRA-OLAH & MARINASI $Protein: 1 sdt perasan jeruk nipis, 1/4 ruas kunyit parut. Campur bumbu, lumuri $Protein. Diamkan 15 menit. (tahap ini melunakkan/menghilangkan bau; cara masak akhir ada di langkah berikut)', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Kukus $Karbo (1 potong (33g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Kukus $Protein (41.8g) bersama bawang merah, jahe hingga lunak. Cocok untuk MPASI', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. PRA-OLAH $Sayur: Rendam air bersih 5 menit, masak tanpa penutup maksimal 5 menit agar rasa getir keluar.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Tumis $Sayur (18.3g) bersama bawang merah hingga lunak. Sesuaikan ukuran potongan dengan usia anak', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, '6. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, '7. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Air jeruk nipis', '1 sdt');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kunyit', '1/4 ruas');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.1 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1.67 g (acuan: 1 butir kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Jahe', '0.42 g (acuan: 1 iris tipis per 100 g bahan)');
    -- Resep Sesi: dinner (Singkong kukus, Sup tempe kedelai murni)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Singkong kukus, Sup tempe kedelai murni', 'dinner', 'lunak (tim)', '35 menit', 'Anda bisa menggunakan bumbu lain, tapi batasi penggunaan garam maksimal 0.17 g dan gula 0 g (tidak boleh diberi gula tambahan) untuk sesi makan ini.',
        318.4, 5.9, 30.4, 13.9, false, 'https://images.unsplash.com/photo-1567620905732-2d1ec7ab7445'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '1.25 potong (32g)', 'karbo', 1, 31.7, 34.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '1 potong (33g)', 'karbo', 2, 33.0, 36.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'AR001', '1.5 sdm (15g)', 'karbo', 3, 15.1, 30.3);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1.5 potong (46g)', 'karbo', 4, 46.5, 51.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP077', '1.25 potong (32g)', 'protein', 1, 32.1, 32.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CP061', '1.25 potong (50g)', 'protein', 2, 49.5, 49.5);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'FR031', '33.9g', 'protein', 3, 33.9, 25.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'GR053', '1.25 potong (39g)', 'protein', 4, 39.3, 31.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR014', '5.5 sdm (28g)', 'lemak', 1, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR015', '5.5 sdm (28g)', 'lemak', 2, 28.0, 28.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KR011', '5.75 sdm (29g)', 'lemak', 3, 28.6, 28.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '2.75 sdm (40g)', 'lemak', 4, 39.6, 39.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR013', '1.75 batang (18g)', 'sayur', 1, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR201', '18.3g', 'sayur', 2, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR212', '18.3g', 'sayur', 3, 18.3, 11.0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'DR097', '18.3g', 'sayur', 4, 18.3, 11.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, '1. Kukus $Karbo (1.25 potong (32g)) bersama kayu manis hingga lunak. Tidak perlu gula tambahan', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, '2. Rebus $Protein (1.25 potong (32g)) bersama bawang merah hingga lunak.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, '3. Rebus $Sayur (1.75 batang (18g)) bersama bawang merah hingga lunak. Jangan terlalu lama agar tidak lembek.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, '4. Tambahkan $Lemak (5.5 sdm (28g)) setelah masakan diangkat, aduk rata.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, '5. Masak hingga sangat lunak, lalu lumatkan dengan garpu. (tekstur sesuai catatan dokter)', '');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Kayu manis', '0.1 g (acuan: 1 potong kecil per 100 g bahan)');
    INSERT INTO recipe_spices (recipe_id, name, unit) VALUES (r_id, 'Bawang merah', '1.28 g (acuan: 1 butir kecil per 100 g bahan)');
    -- Resep Selingan: morning_snack (Rainbow Fruit Yogurt Cup)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Rainbow Fruit Yogurt Cup', 'morning_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'']',
        26.4, 1.1, 0.6, 4.4, false, 'https://images.unsplash.com/photo-1488477181946-6428a0291777'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'JR200', '23.2g', 's1a-0', 1, 23.2, 23.2);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER073', '0.25 potong (12g)', 's1b-0', 1, 11.6, 11.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER039', '0.25 buah (12g)', 's1b-0', 2, 11.9, 11.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER003', '9.4g', 's1b-0', 3, 9.4, 9.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER031', '0.25 buah (11g)', 's1b-0', 4, 10.9, 10.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER054', '0.25 potong (12g)', 's1c-0', 1, 11.6, 11.6);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER200', '8.7g', 's1d-0', 1, 8.7, 8.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'ER201', '10.6g', 's1d-0', 2, 10.6, 10.6);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Potong buah mendekati waktu makan.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Yogurt plain (23.2g): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Pepaya (0.25 potong (12g)): cuci -> potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Mangga (0.25 potong (12g)): cuci -> potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Melon (8.7g): cuci -> potong.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Satukan semua bahan. Tekstur akhir: Lunak, potongan kecil.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 7, 'Sajikan: Cup bening berlapis.', '');
    -- Resep Selingan: afternoon_snack (Bola Ubi Ungu Kacang Merah)
    INSERT INTO recipes (
        name, meal_time, meal_texture, cooking_time, description,
        calories, protein, fat, carbohydrate, is_bookmarked, image_url
    ) VALUES (
        'Bola Ubi Ungu Kacang Merah', 'afternoon_snack', 'lunak (tim)', '20 menit', '[''Porsi disesuaikan ke 55 g matang (50% kapasitas lambung).'', ''Selingan 2: tambahan kalori, tidak dibebankan ke target harian.'']',
        69.5, 2.5, 1.1, 12.9, false, 'https://images.unsplash.com/photo-1509440159596-0249088772ff'
    ) RETURNING id INTO r_id;
    INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed) VALUES (rep_id, r_id, 0);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR200', '1 potong (28g)', 's2a-0', 1, 28.1, 30.9);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR030', '0.75 potong (22g)', 's2a-0', 2, 22.1, 24.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR016', '0.75 potong (21g)', 's2a-0', 3, 21.3, 23.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'BR028', '1 potong (31g)', 's2a-0', 4, 31.2, 34.4);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR026', '0.5 sdm (8g)', 's2b-0', 1, 8.0, 16.1);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR014', '0.5 sdm (8g)', 's2b-0', 2, 7.9, 15.8);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'CR032', '2.5 sdm (26g)', 's2b-0', 3, 25.8, 51.7);
    INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, slot, priority, gram_mentah, gram_matang) VALUES (r_id, 'KP003', '0.5 sdm (8g)', 's2c-0', 1, 8.0, 8.0);
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 1, 'Persiapan: Dapat disiapkan dalam batch kecil.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 2, 'Ubi ungu (1 potong (28g)): kukus hingga lunak.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 3, 'Kacang merah matang (0.5 sdm (8g)): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 4, 'Santan (0.5 sdm (8g)): campur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 5, 'Satukan semua bahan. Tekstur akhir: Lembut, mudah hancur.', '');
    INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url) VALUES (r_id, 6, 'Sajikan: Bola pipih/oval.', '');

END $$;

COMMIT;

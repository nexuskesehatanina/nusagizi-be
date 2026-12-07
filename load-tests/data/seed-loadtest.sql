-- =============================================================================
-- seed-loadtest.sql — Seeder data uji volume realistis untuk Grafana k6
-- Mengacu pada Bagian 4.3 & 6 (Tahap A) RANCANGAN_LOAD_TEST.md:
--   - 1.000 pasangan ibu-anak (40 akun uji pertama: auth0|loadtest-mother-01..40,
--     ditambah 960 data latar belakang untuk volume realistic LEFT JOIN LATERAL)
--   - 10 akun pengasuh (auth0|loadtest-caregiver-01..10) terhubung ke child 01..10
--   - Setiap anak memiliki:
--       * 3 riwayat pertumbuhan (child_growth_reports)
--       * 1 laporan KPSP (child_development_reports)
--       * Menu 7 hari (hari ini .. +6 hari WIB) pada child_menu_statuses,
--         child_nutrition_reports, recipes (dengan bookmark), child_nutrition_recipes,
--         main_ingredients, dan cooking_steps
--   - Notifikasi awal untuk 40 ibu uji & 10 pengasuh uji agar GET /notifications/latest -> 200
--
-- Catatan: Pastikan `auth0_id` untuk 40 ibu & 10 pengasuh disinkronkan dengan `sub`
-- akun Auth0 uji Anda, atau sesuaikan prefix auth0_id di bawah ini.
-- =============================================================================

DO $$
DECLARE
    i INT;
    d INT;
    v_hex TEXT;
    v_user_id UUID;
    v_mother_id UUID;
    v_child_id UUID;
    v_report_id UUID;
    v_recipe_breakfast UUID;
    v_recipe_lunch UUID;
    v_recipe_dinner UUID;
    v_cg_user_id UUID;
    v_cg_id UUID;
    v_today DATE := (now() AT TIME ZONE 'Asia/Jakarta')::date;
    v_target_date DATE;
    v_auth0_sub TEXT;
    v_day_hex TEXT;
BEGIN
    -- Pastikan bahan pokok minimal tersedia
    INSERT INTO ingredients (id, name, category, price, image_url)
    VALUES
        ('AR001', 'Beras giling, mentah', 'Serealia', 'murah', 'ingredients/AR001.jpg'),
        ('GR048', 'Ikan mujahir, segar', 'Hewan Air Tawar', 'sedang', 'ingredients/GR048.jpg'),
        ('DR154', 'Terong, segar', 'Sayur', 'murah', 'ingredients/DR154.jpg')
    ON CONFLICT (id) DO NOTHING;

    -- 1. Seed 1.000 pasangan ibu-anak
    FOR i IN 1..1000 LOOP
        v_hex := lpad(to_hex(i), 12, '0');
        v_user_id   := ('10000000-0000-4000-8000-' || v_hex)::uuid;
        v_mother_id := ('20000000-0000-4000-8000-' || v_hex)::uuid;
        v_child_id  := ('30000000-0000-4000-8000-' || v_hex)::uuid;

        IF i <= 40 THEN
            v_auth0_sub := 'auth0|loadtest-mother-' || lpad(i::text, 2, '0');
        ELSE
            v_auth0_sub := 'auth0|loadtest-bg-' || lpad(i::text, 4, '0');
        END IF;

        INSERT INTO users (id, auth0_id, email, full_name, gender, phone_number)
        VALUES (
            v_user_id,
            v_auth0_sub,
            'loadtest.mother.' || lpad(i::text, 4, '0') || '@nusagizi.test',
            'LoadTest Mother ' || lpad(i::text, 4, '0'),
            'female',
            '0812' || lpad(i::text, 8, '0')
        )
        ON CONFLICT (auth0_id) DO NOTHING;

        INSERT INTO mother_profiles (id, user_id, friend_code)
        VALUES (v_mother_id, v_user_id, 'LT' || lpad(i::text, 4, '0'))
        ON CONFLICT (user_id) DO NOTHING;

        INSERT INTO children (id, mother_profile_id, full_name, gender, birth_date, streak_days, last_streak_date)
        VALUES (
            v_child_id,
            v_mother_id,
            'LoadTest Child ' || lpad(i::text, 4, '0'),
            CASE WHEN i % 2 = 0 THEN 'female'::gender_type ELSE 'male'::gender_type END,
            (v_today - INTERVAL '18 months')::date,
            (i % 7) + 1,
            v_today
        )
        ON CONFLICT (id) DO NOTHING;

        -- 3 histori pertumbuhan agar kurva WHO (S1) memiliki data
        INSERT INTO child_growth_reports (child_id, measured_at, weight_kg, height_cm, head_circumference_cm)
        VALUES
            (v_child_id, v_today - INTERVAL '60 days', 9.80, 76.50, 44.50),
            (v_child_id, v_today - INTERVAL '30 days', 10.10, 77.80, 44.90),
            (v_child_id, v_today - INTERVAL '7 days',  10.40, 79.00, 45.20);

        -- 1 laporan KPSP untuk dashboard summary
        INSERT INTO child_development_reports (child_id, kpsp_score, month_target, next_check_date)
        VALUES (v_child_id, 9, 18, v_today + INTERVAL '90 days');

        -- Menu 7 hari (hari ini s/d +6 hari)
        FOR d IN 0..6 LOOP
            v_target_date := v_today + d;
            v_day_hex := lpad(to_hex(i * 10 + d), 12, '0');
            v_report_id        := ('40000000-0000-4000-8000-' || v_day_hex)::uuid;
            v_recipe_breakfast := ('50000000-0000-4000-8000-' || v_day_hex)::uuid;
            v_recipe_lunch     := ('60000000-0000-4000-8000-' || v_day_hex)::uuid;
            v_recipe_dinner    := ('70000000-0000-4000-8000-' || v_day_hex)::uuid;

            INSERT INTO child_menu_statuses (child_id, menu_date, status)
            VALUES (v_child_id, v_target_date, 'menu_created')
            ON CONFLICT (child_id, menu_date) DO NOTHING;

            INSERT INTO child_nutrition_reports (
                id, child_id, report_date,
                calories, target_calories,
                protein, target_protein,
                fat, target_fat,
                carbohydrate, target_carbohydrate
            )
            VALUES (
                v_report_id, v_child_id, v_target_date,
                310.00, 950.00,
                12.50, 20.00,
                9.50, 32.00,
                42.00, 145.00
            )
            ON CONFLICT (child_id, report_date) DO NOTHING;

            INSERT INTO recipes (id, name, meal_time, meal_texture, calories, protein, carbohydrate, fat, description, cooking_time, is_bookmarked)
            VALUES
                (v_recipe_breakfast, 'Bubur Ikan Mujahir Pagi', 'breakfast', 'tim_lembek', 310.00, 12.50, 42.00, 9.50, 'Menu sarapan bergizi tinggi protein', '20 menit', false),
                (v_recipe_lunch,     'Nasi Tim Ikan & Terong',  'lunch',     'tim_lembek', 330.00, 13.00, 45.00, 10.00, 'Menu makan siang seimbang', '25 menit', true),
                (v_recipe_dinner,    'Sup Tim Lembut Malam',    'dinner',    'tim_lembek', 310.00, 11.50, 44.00, 9.00,  'Menu makan malam mudah cerna', '20 menit', false)
            ON CONFLICT (id) DO NOTHING;

            INSERT INTO child_nutrition_recipes (child_nutrition_report_id, recipe_id, portions_consumed)
            VALUES
                (v_report_id, v_recipe_breakfast, 1.00),
                (v_report_id, v_recipe_lunch,     0.00),
                (v_report_id, v_recipe_dinner,    0.00)
            ON CONFLICT (child_nutrition_report_id, recipe_id) DO NOTHING;

            -- Detail bahan & langkah cukup untuk hari ke-0 (hari ini) agar seed cepat
            IF d = 0 THEN
                INSERT INTO main_ingredients (recipe_id, ingredient_id, unit, priority, slot)
                VALUES
                    (v_recipe_breakfast, 'AR001', '50 gr', 1, 'karbohidrat'),
                    (v_recipe_breakfast, 'GR048', '40 gr', 1, 'protein_hewani'),
                    (v_recipe_lunch,     'AR001', '55 gr', 1, 'karbohidrat'),
                    (v_recipe_lunch,     'GR048', '45 gr', 1, 'protein_hewani'),
                    (v_recipe_dinner,    'AR001', '50 gr', 1, 'karbohidrat')
                ON CONFLICT (recipe_id, ingredient_id) DO NOTHING;

                INSERT INTO cooking_steps (recipe_id, step_number, instruction, image_url)
                VALUES
                    (v_recipe_breakfast, 1, 'Cuci bersih beras dan ikan mujahir.', 'steps/default-1.jpg'),
                    (v_recipe_lunch,     1, 'Siapkan bahan dan kukus ikan.', 'steps/default-1.jpg'),
                    (v_recipe_dinner,    1, 'Rebus bahan hingga matang merata.', 'steps/default-1.jpg')
                ON CONFLICT (recipe_id, step_number) DO NOTHING;
            END IF;
        END LOOP;

        -- Seed 1 notifikasi untuk 40 ibu uji agar GET /notifications/latest -> 200
        IF i <= 40 THEN
            INSERT INTO notifications (user_id, title, message, notification_type)
            VALUES (v_user_id, 'Selamat Datang', 'Menu harian anak sudah siap.', 'new_menu_reminder');
        END IF;
    END LOOP;

    -- 2. Seed 10 Pengasuh (Caregiver) & hubungkan ke Child 01..10
    FOR i IN 1..10 LOOP
        v_hex := lpad(to_hex(i), 12, '0');
        v_cg_user_id := ('80000000-0000-4000-8000-' || v_hex)::uuid;
        v_cg_id      := ('90000000-0000-4000-8000-' || v_hex)::uuid;
        v_child_id   := ('30000000-0000-4000-8000-' || v_hex)::uuid;

        INSERT INTO users (id, auth0_id, email, full_name, gender, phone_number)
        VALUES (
            v_cg_user_id,
            'auth0|loadtest-caregiver-' || lpad(i::text, 2, '0'),
            'loadtest.caregiver.' || lpad(i::text, 2, '0') || '@nusagizi.test',
            'LoadTest Caregiver ' || lpad(i::text, 2, '0'),
            'female',
            '0813' || lpad(i::text, 8, '0')
        )
        ON CONFLICT (auth0_id) DO NOTHING;

        INSERT INTO caregiver_profiles (id, user_id)
        VALUES (v_cg_id, v_cg_user_id)
        ON CONFLICT (user_id) DO NOTHING;

        INSERT INTO caregiver_engagements (caregiver_profile_id, child_id)
        VALUES (v_cg_id, v_child_id)
        ON CONFLICT DO NOTHING;

        INSERT INTO notifications (user_id, title, message, notification_type)
        VALUES (v_cg_user_id, 'Pengingat Makan', 'Waktunya mencatat asupan makan anak.', 'meal_reminder');
    END LOOP;
END $$;

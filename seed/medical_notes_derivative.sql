-- =========================================================================
-- SEEDER MEDICAL NOTES (JAN - DES) DENGAN PURE SQL CTE
-- =========================================================================

WITH child_ids(id) AS (
    -- 1. Daftar 3 ID Anak dari children.sql
    VALUES 
    ('0c4b4722-a02d-46d4-8d25-d420ba2b7f89'::UUID),
    ('61fa1c7e-81f9-4960-b226-af43f57e8b62'::UUID),
    ('88e88505-c619-4e95-9e7a-7749d9539468'::UUID)
),
months(m) AS (
    -- 2. Daftar Bulan (Januari s/d Desember)
    SELECT generate_series(1, 12)
),
note_multipliers(mult) AS (
    -- 3. Multiplier untuk mendapatkan 1 atau 2 notes
    VALUES (1), (2)
),
notes_base AS (
    -- 4. Merakit kerangka baris medical notes (Maret, Juni, Sept, Des punya 2 notes)
    SELECT 
        c.id AS child_id,
        m.m AS month,
        n.mult AS note_idx,
        gen_random_uuid() AS note_id
    FROM child_ids c
    CROSS JOIN months m
    CROSS JOIN note_multipliers n
    WHERE NOT (n.mult = 2 AND m.m NOT IN (3, 6, 9, 12)) 
),
inserted_notes AS (
    -- 5. EKSEKUSI INSERT tabel utama (medical_notes) dengan kolom baru
    INSERT INTO medical_notes (
        id, 
        child_id, 
        doctor_name, 
        str_number, 
        start_date, 
        end_date,
        max_sugar,
        max_sodium,
        max_liquid,
        primary_intervention_goal,
        evaluation_date,
        evaluation_target
    )
    SELECT 
        note_id,
        child_id,
        (ARRAY['dr. Tirta', 'dr. Mesty', 'dr. Budi', 'dr. Ani', 'dr. Richard'])[floor(random() * 5 + 1)],
        'STR/' || lpad((floor(random() * 999999))::TEXT, 6, '0') || '/2026',
        make_date(2026, month, 1),
        make_date(2026, month, 28),
        NULL,
        (ARRAY['500mg/hari', '800mg/hari', '1000mg/hari', NULL])[floor(random() * 4 + 1)],
        (ARRAY[1000, 1200, 1500, NULL])[floor(random() * 4 + 1)],
        (ARRAY['maintenance', 'kejar_tumbuh', 'penurunan_bb'])[floor(random() * 3 + 1)],
        make_date(2026, month, 15),
        (ARRAY['pemantauan_gizi', 'perbaikan_pola_makan', 'evaluasi_kepatuhan'])[floor(random() * 3 + 1)]
    FROM notes_base
    RETURNING id
),
inserted_textures AS (
    -- 6. EKSEKUSI INSERT food_textures (1-3 textures per medical note)
    INSERT INTO food_textures (medical_note_id, texture_name)
    SELECT 
        id,
        texture
    FROM inserted_notes
    CROSS JOIN LATERAL (
        SELECT unnest(
            (ARRAY['Lunak', 'Halus', 'Cincang'])[1:(floor(random() * 3 + 1))::INT]
        ) AS texture
    ) textures
),
inserted_prohibitions AS (
    -- 7. EKSEKUSI INSERT pantangan (1 buah per medical note)
    INSERT INTO medical_restrictions (medical_note_id, type, substance_name)
    SELECT 
        id,
        'prohibition',
        (ARRAY['Makanan Manis', 'Makanan Keras', 'Serat Tinggi', 'Garam Berlebih'])[floor(random() * 4 + 1)]
    FROM inserted_notes
),
inserted_spices AS (
    -- 8. EKSEKUSI INSERT spice restrictions (1 buah per medical note)
    INSERT INTO medical_restrictions (medical_note_id, type, substance_name)
    SELECT 
        id,
        'spice',
        (ARRAY['Cabai', 'Merica', 'Jahe', 'Bawang Putih'])[floor(random() * 4 + 1)]
    FROM inserted_notes
),
inserted_methods AS (
    -- 9. Metode masak yang dihindari: pilih nilai kanonis berbeda dari metode prioritas
    INSERT INTO medical_restrictions (medical_note_id, type, substance_name)
    SELECT 
        n.id,
        'cooking_method',
        'Goreng'
    FROM inserted_notes n
),
inserted_priority_ingredients AS (
    -- 10. Bahan prioritas dengan nama kanonis
    INSERT INTO priority_items (medical_note_id, priority_type, item_name, quantity)
    SELECT 
        id,
        'ingredient',
        ingredient.name,
        (floor(random() * 7 + 1))::INT
    FROM inserted_notes
    CROSS JOIN LATERAL (
        SELECT unnest(ARRAY['Telur ayam ras', 'Daging Ayam']) AS name
        ORDER BY random()
        LIMIT 2
    ) ingredient
),
inserted_priority_cooking_methods AS (
    -- 11. Metode prioritas dipilih dari enum kanonis selain Goreng (yang dihindari)
    INSERT INTO priority_items (medical_note_id, priority_type, item_name, quantity)
    SELECT 
        id,
        'cooking_method',
        method.name,
        (floor(random() * 7 + 1))::INT
    FROM inserted_notes
    CROSS JOIN LATERAL (
        SELECT m.name
        FROM unnest(ARRAY['Kukus', 'Rebus', 'Tumis', 'Goreng', 'Orak-arik', 'Panggang']) AS m(name)
        WHERE m.name <> 'Goreng'
        ORDER BY random()
        LIMIT 1
    ) method
)
-- 12. EKSEKUSI AKHIR INSERT 4 nutrisi per medical note
INSERT INTO daily_nutrition_targets (medical_note_id, nutrient, quantity)
SELECT 
    id,
    nutrient_type,
    floor(random() * 80 + 20)
FROM inserted_notes
CROSS JOIN unnest(ARRAY['calorie', 'protein', 'fat', 'carbohydrate']::nutrient_type[]) AS nutrient_type;

-- 000014: Add friend_code to mother_profiles and backfill existing rows.

ALTER TABLE mother_profiles
    ADD COLUMN IF NOT EXISTS friend_code VARCHAR(10) NULL;

-- Backfill: loop setiap baris mother_profiles yang friend_code-nya masih NULL
DO $$
DECLARE
    r RECORD;
    new_code VARCHAR(10);
    chars CONSTANT TEXT := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    i INT;
    collision BOOLEAN;
BEGIN
    FOR r IN SELECT id FROM mother_profiles WHERE friend_code IS NULL LOOP
        LOOP
            new_code := '';
            FOR i IN 1..5 LOOP
                new_code := new_code || substr(chars, floor(random() * 31 + 1)::int, 1);
            END LOOP;

            -- Pastikan kode unik dan belum pernah dipakai
            SELECT EXISTS(SELECT 1 FROM mother_profiles WHERE friend_code = new_code) INTO collision;
            IF NOT collision THEN
                UPDATE mother_profiles SET friend_code = new_code WHERE id = r.id;
                EXIT;
            END IF;
        END LOOP;
    END LOOP;
END $$;

ALTER TABLE mother_profiles
    DROP CONSTRAINT IF EXISTS mother_profiles_friend_code_key,
    ADD CONSTRAINT mother_profiles_friend_code_key UNIQUE (friend_code);


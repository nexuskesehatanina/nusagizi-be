ALTER TABLE mother_profiles
    DROP CONSTRAINT IF EXISTS mother_profiles_friend_code_key;

ALTER TABLE mother_profiles
    DROP COLUMN IF EXISTS friend_code;

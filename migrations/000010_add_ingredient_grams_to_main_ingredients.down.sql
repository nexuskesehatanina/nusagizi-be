ALTER TABLE main_ingredients
    DROP CONSTRAINT IF EXISTS main_ingredients_gram_matang_positive,
    DROP CONSTRAINT IF EXISTS main_ingredients_gram_matang_nonnegative,
    DROP CONSTRAINT IF EXISTS main_ingredients_gram_mentah_positive,
    DROP CONSTRAINT IF EXISTS main_ingredients_gram_mentah_nonnegative,
    DROP COLUMN IF EXISTS gram_matang,
    DROP COLUMN IF EXISTS gram_mentah;

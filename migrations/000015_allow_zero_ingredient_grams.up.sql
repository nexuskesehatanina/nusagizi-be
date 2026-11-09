ALTER TABLE main_ingredients
    DROP CONSTRAINT IF EXISTS main_ingredients_gram_mentah_positive,
    DROP CONSTRAINT IF EXISTS main_ingredients_gram_matang_positive;

ALTER TABLE main_ingredients
    ADD CONSTRAINT main_ingredients_gram_mentah_positive
        CHECK (gram_mentah IS NULL OR gram_mentah >= 0),
    ADD CONSTRAINT main_ingredients_gram_matang_positive
        CHECK (gram_matang IS NULL OR gram_matang >= 0);

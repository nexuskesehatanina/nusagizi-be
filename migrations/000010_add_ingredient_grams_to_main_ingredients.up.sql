ALTER TABLE main_ingredients
    ADD COLUMN gram_mentah NUMERIC(10,3),
    ADD COLUMN gram_matang NUMERIC(10,3);

ALTER TABLE main_ingredients
    ADD CONSTRAINT main_ingredients_gram_mentah_positive
        CHECK (gram_mentah IS NULL OR gram_mentah > 0),
    ADD CONSTRAINT main_ingredients_gram_matang_positive
        CHECK (gram_matang IS NULL OR gram_matang > 0);


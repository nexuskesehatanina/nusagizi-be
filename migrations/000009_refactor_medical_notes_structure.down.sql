DROP TABLE IF EXISTS priority_items;
DROP TABLE IF EXISTS food_textures;

DROP TYPE IF EXISTS priority_type;

DROP TABLE IF EXISTS medical_restrictions;

DROP TYPE IF EXISTS medical_restriction_type;
CREATE TYPE medical_restriction_type AS ENUM ('prohibition', 'allergy');

CREATE TABLE medical_restrictions (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    medical_note_id  UUID NOT NULL REFERENCES medical_notes(id) ON DELETE CASCADE,
    type             medical_restriction_type NOT NULL,
    item_name        TEXT NOT NULL,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_medical_restrictions_note_id ON medical_restrictions(medical_note_id);
CREATE TRIGGER trg_medical_restrictions_updated_at BEFORE UPDATE ON medical_restrictions
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

ALTER TABLE medical_notes
    DROP COLUMN IF EXISTS str_number,
    DROP COLUMN IF EXISTS start_date,
    DROP COLUMN IF EXISTS end_date,
    DROP COLUMN IF EXISTS max_sugar,
    DROP COLUMN IF EXISTS max_sodium,
    DROP COLUMN IF EXISTS max_liquid,
    DROP COLUMN IF EXISTS primary_intervention_goal,
    DROP COLUMN IF EXISTS evaluation_date,
    DROP COLUMN IF EXISTS evaluation_target;

ALTER TABLE medical_notes
    ADD COLUMN facility_name VARCHAR(150) NOT NULL,
    ADD COLUMN recommendation TEXT NOT NULL,
    ADD COLUMN valid_until DATE NOT NULL;

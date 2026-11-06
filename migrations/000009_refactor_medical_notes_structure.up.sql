DROP TABLE IF EXISTS medical_restrictions;

DROP TYPE IF EXISTS medical_restriction_type;
CREATE TYPE medical_restriction_type AS ENUM ('prohibition', 'spice', 'cooking_method');

CREATE TYPE priority_type AS ENUM ('ingredient', 'cooking_method');

CREATE TABLE medical_restrictions (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    medical_note_id  UUID NOT NULL REFERENCES medical_notes(id) ON DELETE CASCADE,
    type             medical_restriction_type NOT NULL,
    substance_name   VARCHAR(150) NOT NULL,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_medical_restrictions_note_id ON medical_restrictions(medical_note_id);
CREATE TRIGGER trg_medical_restrictions_updated_at BEFORE UPDATE ON medical_restrictions
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

ALTER TABLE medical_notes
    DROP COLUMN IF EXISTS facility_name,
    DROP COLUMN IF EXISTS recommendation,
    DROP COLUMN IF EXISTS valid_until;

ALTER TABLE medical_notes
    ADD COLUMN str_number VARCHAR(100) NOT NULL,
    ADD COLUMN start_date DATE NOT NULL,
    ADD COLUMN end_date DATE NOT NULL,
    ADD COLUMN max_sugar VARCHAR(50),
    ADD COLUMN max_sodium VARCHAR(50),
    ADD COLUMN max_liquid INTEGER,
    ADD COLUMN primary_intervention_goal TEXT NOT NULL,
    ADD COLUMN evaluation_date DATE NOT NULL,
    ADD COLUMN evaluation_target TEXT NOT NULL;

CREATE TABLE food_textures (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    medical_note_id  UUID NOT NULL REFERENCES medical_notes(id) ON DELETE CASCADE,
    texture_name     VARCHAR(100) NOT NULL,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_food_textures_note_id ON food_textures(medical_note_id);
CREATE TRIGGER trg_food_textures_updated_at BEFORE UPDATE ON food_textures
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE priority_items (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    medical_note_id  UUID NOT NULL REFERENCES medical_notes(id) ON DELETE CASCADE,
    priority_type    priority_type NOT NULL,
    item_name        VARCHAR(150) NOT NULL,
    quantity         INTEGER NOT NULL,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_priority_items_note_id ON priority_items(medical_note_id);
CREATE TRIGGER trg_priority_items_updated_at BEFORE UPDATE ON priority_items
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

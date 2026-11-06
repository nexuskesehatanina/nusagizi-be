CREATE TYPE child_menu_status AS ENUM (
    'menu_created',
    'need_catatan_dokter',
    'refer_urgent'
);

CREATE TABLE IF NOT EXISTS child_menu_statuses (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    child_id    UUID NOT NULL REFERENCES children(id) ON DELETE CASCADE,
    menu_date   DATE NOT NULL,
    status      child_menu_status NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (child_id, menu_date)
);

CREATE INDEX IF NOT EXISTS idx_child_menu_statuses_child_date
    ON child_menu_statuses(child_id, menu_date);

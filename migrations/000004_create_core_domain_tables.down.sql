DROP TABLE IF EXISTS qr_logs;

DROP TABLE IF EXISTS qr_tokens;

DROP TABLE IF EXISTS notifications;

DROP TABLE IF EXISTS daily_nutrition_targets;

DROP TABLE IF EXISTS medical_restrictions;

DROP TABLE IF EXISTS medical_notes;

DROP TABLE IF EXISTS medical_relationships;

DROP TABLE IF EXISTS caregiver_engagements;

DROP TABLE IF EXISTS photo_shares;

DROP TABLE IF EXISTS contacts;

DROP TABLE IF EXISTS child_photos;

DROP TABLE IF EXISTS recipe_spices;

DROP TABLE IF EXISTS cooking_steps;

DROP TABLE IF EXISTS main_ingredients;

DROP TABLE IF EXISTS ingredients;

DROP TABLE IF EXISTS child_nutrition_recipes;

DROP TABLE IF EXISTS recipes;

DROP TABLE IF EXISTS child_nutrition_reports;

DROP TABLE IF EXISTS checklist_milestone_progress;

DROP TABLE IF EXISTS development_report_recommendations;

DROP TABLE IF EXISTS recommended_actions;

DROP TABLE IF EXISTS assessment_kpsp_answers;

DROP TABLE IF EXISTS assessment_kpsp_questions;

DROP TABLE IF EXISTS child_development_reports;

DROP TABLE IF EXISTS child_growth_reports;

DROP TABLE IF EXISTS child_allergy_profiles;

DROP TABLE IF EXISTS child_chronic_disease_profiles;

DROP TABLE IF EXISTS child_diet_profiles;

DROP TABLE IF EXISTS favorite_texture_profiles;

DROP TABLE IF EXISTS favorite_food_profiles;

DROP TABLE IF EXISTS children;

DROP TABLE IF EXISTS doctor_profiles;

DROP TABLE IF EXISTS caregiver_profiles;

DROP TABLE IF EXISTS mother_profiles;

DROP TRIGGER IF EXISTS trg_users_updated_at ON users;

ALTER TABLE users
ADD COLUMN role VARCHAR(50),
DROP COLUMN IF EXISTS full_name,
DROP COLUMN IF EXISTS gender,
DROP COLUMN IF EXISTS phone_number,
DROP COLUMN IF EXISTS photo_url,
DROP COLUMN IF EXISTS deleted_at;

DROP TYPE IF EXISTS medical_restriction_type;

DROP TYPE IF EXISTS child_photo_visibility;

DROP TYPE IF EXISTS meal_time_type;

DROP TYPE IF EXISTS developmental_domain;

DROP TYPE IF EXISTS child_allergy_type;

DROP TYPE IF EXISTS notification_type;

DROP TYPE IF EXISTS gender_type;

DROP TYPE IF EXISTS nutrient_type;

DROP FUNCTION IF EXISTS set_updated_at ();

DROP EXTENSION IF EXISTS pgcrypto;
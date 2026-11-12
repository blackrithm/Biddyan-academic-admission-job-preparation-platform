CREATE TABLE IF NOT EXISTS viva_interviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  category TEXT NOT NULL CHECK (category IN (
    'bcs',
    'bank',
    'teacher_registration',
    'bar_council',
    'non_cadre',
    'government_job',
    'private_job'
  )),
  subcategory TEXT,
  candidate_gender TEXT NOT NULL DEFAULT 'male'
    CHECK (candidate_gender IN ('male', 'female')),
  summary TEXT NOT NULL DEFAULT '',
  interview_date DATE NOT NULL,
  turns JSONB NOT NULL CHECK (jsonb_typeof(turns) = 'array'),
  is_published BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE viva_interviews
  ADD COLUMN IF NOT EXISTS subcategory TEXT;

ALTER TABLE viva_interviews
  ADD COLUMN IF NOT EXISTS candidate_gender TEXT NOT NULL DEFAULT 'male';

DO $$
BEGIN
  ALTER TABLE viva_interviews
    ADD CONSTRAINT viva_interviews_candidate_gender_check
    CHECK (candidate_gender IN ('male', 'female'));
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

DO $$
BEGIN
  ALTER TABLE viva_interviews
    ADD CONSTRAINT viva_interviews_subcategory_check
    CHECK (subcategory IS NULL OR subcategory IN (
      'administration',
      'foreign_service',
      'police',
      'customs',
      'health',
      'teacher',
      'other'
    ));
EXCEPTION
  WHEN duplicate_object THEN NULL;
END $$;

CREATE INDEX IF NOT EXISTS viva_interviews_published_date_idx
  ON viva_interviews (interview_date DESC)
  WHERE is_published = TRUE;

CREATE INDEX IF NOT EXISTS viva_interviews_category_idx
  ON viva_interviews (category);

CREATE INDEX IF NOT EXISTS viva_interviews_subcategory_idx
  ON viva_interviews (subcategory);
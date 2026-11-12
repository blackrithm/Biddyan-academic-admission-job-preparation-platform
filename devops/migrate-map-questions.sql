CREATE TABLE IF NOT EXISTS map_questions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  country_code CHAR(2) NOT NULL,
  country_name TEXT NOT NULL,
  subtopic TEXT NOT NULL,
  question TEXT NOT NULL,
  answer TEXT NOT NULL,
  explanation TEXT NOT NULL DEFAULT '',
  is_published BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (country_code ~ '^[A-Z]{2}$')
);

CREATE INDEX IF NOT EXISTS map_questions_country_topic_idx
  ON map_questions (country_code, subtopic);

CREATE INDEX IF NOT EXISTS map_questions_published_idx
  ON map_questions (country_code, created_at DESC)
  WHERE is_published = TRUE;
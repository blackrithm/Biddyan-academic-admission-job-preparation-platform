CREATE TABLE IF NOT EXISTS publications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  type TEXT NOT NULL CHECK (type IN ('job', 'routine', 'result')),
  title TEXT NOT NULL,
  summary TEXT NOT NULL DEFAULT '',
  content TEXT NOT NULL DEFAULT '',
  image_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
  website_url TEXT,
  apply_url TEXT,
  pdf_url TEXT,
  published_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE publications ADD COLUMN IF NOT EXISTS content TEXT NOT NULL DEFAULT '';
ALTER TABLE publications ADD COLUMN IF NOT EXISTS image_urls JSONB NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE publications ADD COLUMN IF NOT EXISTS website_url TEXT;
ALTER TABLE publications ADD COLUMN IF NOT EXISTS apply_url TEXT;
ALTER TABLE publications ALTER COLUMN pdf_url DROP NOT NULL;

CREATE INDEX IF NOT EXISTS publications_published_at_idx
  ON publications (published_at DESC);
CREATE TABLE IF NOT EXISTS learning_content (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  kind TEXT NOT NULL CHECK (kind IN (
    'current_affair',
    'grammar',
    'photo_card',
    'math_trick'
  )),
  topic TEXT NOT NULL,
  subtopic TEXT NOT NULL DEFAULT '',
  title TEXT NOT NULL,
  summary TEXT NOT NULL DEFAULT '',
  content TEXT NOT NULL,
  image_url TEXT,
  published_at DATE NOT NULL DEFAULT CURRENT_DATE,
  is_published BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS learning_content_kind_topic_date_idx
  ON learning_content (kind, topic, published_at DESC)
  WHERE is_published = TRUE;

CREATE INDEX IF NOT EXISTS learning_content_subtopic_idx
  ON learning_content (kind, topic, subtopic);
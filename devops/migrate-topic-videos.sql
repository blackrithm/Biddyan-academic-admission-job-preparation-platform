ALTER TABLE topics
  DROP CONSTRAINT IF EXISTS topics_question_type_check;

ALTER TABLE topics
  ADD CONSTRAINT topics_question_type_check
  CHECK (question_type IN ('mcq', 'written', 'video'));

CREATE TABLE IF NOT EXISTS topic_videos (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  topic_id UUID NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
  title VARCHAR(255) NOT NULL,
  video_url TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS topic_videos_topic_created_idx
  ON topic_videos (topic_id, created_at DESC);

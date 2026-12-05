CREATE TABLE IF NOT EXISTS written_exam_answer_submissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    batch_id UUID NOT NULL REFERENCES exam_batches(id) ON DELETE CASCADE,
    exam_id UUID NOT NULL REFERENCES exams(id) ON DELETE CASCADE,
    question_id UUID NOT NULL REFERENCES written_questions(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    image_url TEXT NOT NULL,
    strokes JSONB NOT NULL DEFAULT '[]'::jsonb,
    marks_awarded NUMERIC(6, 2) CHECK (marks_awarded IS NULL OR marks_awarded >= 0),
    feedback TEXT NOT NULL DEFAULT '',
    reviewed_at TIMESTAMPTZ,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, exam_id, question_id)
);

CREATE INDEX IF NOT EXISTS idx_written_answer_submissions_batch_status
    ON written_exam_answer_submissions(batch_id, marks_awarded, submitted_at DESC);

CREATE INDEX IF NOT EXISTS idx_written_answer_submissions_user_exam
    ON written_exam_answer_submissions(user_id, exam_id, submitted_at DESC);
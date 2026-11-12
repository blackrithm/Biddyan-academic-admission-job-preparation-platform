BEGIN;

ALTER TABLE public.exams
    ADD COLUMN IF NOT EXISTS pass_mark DECIMAL(6, 2);

UPDATE public.exams
SET pass_mark = ROUND(total_marks * 0.40, 2)
WHERE pass_mark IS NULL;

ALTER TABLE public.exams
    ALTER COLUMN pass_mark SET DEFAULT 0,
    ALTER COLUMN pass_mark SET NOT NULL,
    ADD COLUMN IF NOT EXISTS created_by UUID;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'exams_created_by_fkey'
          AND conrelid = 'public.exams'::regclass
    ) THEN
        ALTER TABLE public.exams
            ADD CONSTRAINT exams_created_by_fkey
            FOREIGN KEY (created_by)
            REFERENCES public.users(id)
            ON DELETE SET NULL;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_exams_created_by
    ON public.exams(created_by);

ALTER TABLE public.user_exam_attempts
    ADD COLUMN IF NOT EXISTS rank INTEGER;

CREATE INDEX IF NOT EXISTS idx_attempts_leaderboard_fallback
    ON public.user_exam_attempts(exam_id, score DESC, submitted_at ASC);

CREATE TABLE IF NOT EXISTS public.user_answers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    attempt_id UUID NOT NULL
        REFERENCES public.user_exam_attempts(id) ON DELETE CASCADE,
    question_id UUID NOT NULL
        REFERENCES public.questions(id) ON DELETE CASCADE,
    selected_option CHAR(1) NOT NULL
        CHECK (selected_option IN ('A', 'B', 'C', 'D')),
    is_correct BOOLEAN NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_user_answers_attempt_id
    ON public.user_answers(attempt_id);

COMMIT;
ALTER TABLE exam_batches
    ADD COLUMN IF NOT EXISTS short_description TEXT NOT NULL DEFAULT '',
    ADD COLUMN IF NOT EXISTS original_price NUMERIC(10, 2),
    ADD COLUMN IF NOT EXISTS exam_count_override INTEGER,
    ADD COLUMN IF NOT EXISTS enrolled_count_override INTEGER,
    ADD COLUMN IF NOT EXISTS batch_question_type VARCHAR(16);

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'exam_batches_original_price_check'
    ) THEN
        ALTER TABLE exam_batches
            ADD CONSTRAINT exam_batches_original_price_check
            CHECK (original_price IS NULL OR original_price >= price);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'exam_batches_exam_count_override_check'
    ) THEN
        ALTER TABLE exam_batches
            ADD CONSTRAINT exam_batches_exam_count_override_check
            CHECK (exam_count_override IS NULL OR exam_count_override >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'exam_batches_enrolled_count_override_check'
    ) THEN
        ALTER TABLE exam_batches
            ADD CONSTRAINT exam_batches_enrolled_count_override_check
            CHECK (enrolled_count_override IS NULL OR enrolled_count_override >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'exam_batches_question_type_check'
    ) THEN
        ALTER TABLE exam_batches
            ADD CONSTRAINT exam_batches_question_type_check
            CHECK (batch_question_type IS NULL OR batch_question_type IN ('mcq', 'written', 'both'));
    END IF;
END $$;
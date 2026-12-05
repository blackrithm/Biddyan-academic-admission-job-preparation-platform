ALTER TABLE exam_batch_exams
    ADD COLUMN IF NOT EXISTS group_name VARCHAR(100);
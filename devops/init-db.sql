-- Enable UUID generation support
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Drop existing tables if they exist to allow clean rebuilds
DROP TABLE IF EXISTS user_answers CASCADE;
DROP TABLE IF EXISTS user_exam_attempts CASCADE;
DROP TABLE IF EXISTS users CASCADE;
DROP TABLE IF EXISTS exam_questions CASCADE;
DROP TABLE IF EXISTS exams CASCADE;
DROP TABLE IF EXISTS questions CASCADE;
DROP TABLE IF EXISTS topics CASCADE;

-- 1. Topics Table (Hierarchical category lookup e.g. Subject > Chapter > Sub-topic)
CREATE TABLE topics (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL,
    parent_id UUID REFERENCES topics(id) ON DELETE CASCADE,
    sort_order INTEGER NOT NULL DEFAULT 0,
    question_type VARCHAR(16) NOT NULL DEFAULT 'mcq' CHECK (question_type IN ('mcq', 'written', 'video')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- B-Tree index for quick resolution of subtopic listings
CREATE INDEX idx_topics_parent_id ON topics(parent_id);

CREATE TABLE topic_videos (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    topic_id UUID NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    video_url TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_topic_videos_topic_created
    ON topic_videos(topic_id, created_at DESC);

-- Default Biddyan taxonomy: one main category is selected before its
-- sub-categories and questions are assigned.
INSERT INTO topics (name) VALUES
    ('Academic'),
    ('Admission'),
    ('Job');

INSERT INTO topics (name, parent_id)
SELECT child.name, parent.id
FROM (VALUES
    ('SSC', 'Academic'),
    ('HSC', 'Academic'),
    ('Varsity', 'Admission'),
    ('Engineering', 'Admission'),
    ('Medical', 'Admission'),
    ('Agriculture', 'Admission'),
    ('BCS', 'Job'),
    ('Bank', 'Job')
) AS child(name, parent_name)
JOIN topics parent ON parent.name = child.parent_name AND parent.parent_id IS NULL;

-- 2. Questions Table
CREATE TABLE questions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    topic_id UUID NOT NULL REFERENCES topics(id) ON DELETE RESTRICT,
    question_text TEXT NOT NULL,
    option_a TEXT NOT NULL,
    option_b TEXT NOT NULL,
    option_c TEXT NOT NULL,
    option_d TEXT NOT NULL,
    correct_option CHAR(1) NOT NULL CHECK (correct_option IN ('A', 'B', 'C', 'D')),
    explanation TEXT,
    previous_years TEXT[] DEFAULT '{}', -- e.g. ARRAY['43rd BCS', 'Primary 2022']
    difficulty_level VARCHAR(50) DEFAULT 'medium' CHECK (difficulty_level IN ('easy', 'medium', 'hard')),
    exam_type VARCHAR(100),
    question_set VARCHAR(100),
    source VARCHAR(100) DEFAULT 'admin',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Optimize filters by category
CREATE INDEX idx_questions_topic_id ON questions(topic_id);
-- GIN (Generalized Inverted Index) for array intersections (millions of rows lookups on tags in microseconds)
CREATE INDEX idx_questions_previous_years ON questions USING gin(previous_years);
CREATE INDEX idx_questions_exam_type_set ON questions(exam_type, question_set);

-- Written questions use a separate table because they do not have MCQ options.
CREATE TABLE written_questions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    topic_id UUID NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
    question_text TEXT NOT NULL,
    model_answer TEXT NOT NULL DEFAULT '',
    marks DECIMAL(6, 2) NOT NULL DEFAULT 10 CHECK (marks > 0),
    previous_years TEXT[] NOT NULL DEFAULT '{}',
    difficulty_level VARCHAR(50) NOT NULL DEFAULT 'medium'
        CHECK (difficulty_level IN ('easy', 'medium', 'hard')),
    exam_type VARCHAR(100),
    question_set VARCHAR(100),
    source VARCHAR(100) NOT NULL DEFAULT 'admin',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_written_questions_topic_id ON written_questions(topic_id);

CREATE TABLE written_question_sets (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    topic_id UUID NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
    format VARCHAR(16) NOT NULL CHECK (format IN ('cq', 'written')),
    title VARCHAR(255) NOT NULL DEFAULT '',
    stimulus TEXT NOT NULL DEFAULT '',
    exam_type VARCHAR(100),
    question_set VARCHAR(100),
    previous_years TEXT[] NOT NULL DEFAULT '{}',
    difficulty_level VARCHAR(50) NOT NULL DEFAULT 'medium'
        CHECK (difficulty_level IN ('easy', 'medium', 'hard')),
    source VARCHAR(100) NOT NULL DEFAULT 'admin',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE written_questions
    ADD COLUMN set_id UUID REFERENCES written_question_sets(id) ON DELETE CASCADE,
    ADD COLUMN item_order INTEGER NOT NULL DEFAULT 1;

CREATE INDEX idx_written_questions_set_order
    ON written_questions(set_id, item_order);

CREATE TABLE written_exam_submissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL,
    topic_id UUID NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
    answers JSONB NOT NULL,
    review_status VARCHAR(24) NOT NULL DEFAULT 'pending'
        CHECK (review_status IN ('pending', 'reviewed')),
    submitted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_written_submissions_user
    ON written_exam_submissions(user_id, submitted_at DESC);

-- Demo question-bank content
INSERT INTO topics (id, name, parent_id) VALUES
    ('10000000-0000-4000-8000-000000000001', 'বাংলা ভাষা ও সাহিত্য',
      (SELECT id FROM topics WHERE name = 'BCS' LIMIT 1)),
    ('10000000-0000-4000-8000-000000000002', 'বাংলাদেশ বিষয়াবলি',
      (SELECT id FROM topics WHERE name = 'BCS' LIMIT 1)),
    ('10000000-0000-4000-8000-000000000003', 'English Grammar',
      (SELECT id FROM topics WHERE name = 'BCS' LIMIT 1)),
    ('10000000-0000-4000-8000-000000000004', 'গণিত',
      (SELECT id FROM topics WHERE name = 'SSC' LIMIT 1))
ON CONFLICT (id) DO NOTHING;

INSERT INTO questions (
    id, topic_id, question_text, option_a, option_b, option_c, option_d,
    correct_option, explanation, previous_years, difficulty_level,
    exam_type, question_set, source
) VALUES
    ('20000000-0000-4000-8000-000000000001',
     '10000000-0000-4000-8000-000000000001',
     'বাংলা ভাষার আদি নিদর্শন কোনটি?', 'চর্যাপদ', 'শ্রীকৃষ্ণকীর্তন', 'মঙ্গলকাব্য', 'গীতাঞ্জলি',
     'A', 'চর্যাপদ বাংলা ভাষার প্রাচীনতম নিদর্শন।', ARRAY['43rd BCS'], 'easy', 'BCS প্রিলিমিনারি', 'Set A', 'demo'),
    ('20000000-0000-4000-8000-000000000002',
     '10000000-0000-4000-8000-000000000002',
     'বাংলাদেশের জাতীয় সংসদ ভবনের স্থপতি কে?', 'এফ আর খান', 'লুই আই কান', 'মাজহারুল ইসলাম', 'পল রুডলফ',
     'B', 'জাতীয় সংসদ ভবনের নকশা করেন লুই আই কান।', ARRAY['44th BCS'], 'easy', 'BCS প্রিলিমিনারি', 'Set A', 'demo'),
    ('20000000-0000-4000-8000-000000000003',
     '10000000-0000-4000-8000-000000000003',
     'Choose the correct article: He is ___ honest person.', 'a', 'an', 'the', 'no article',
     'B', 'Honest begins with a vowel sound, so an is correct.', ARRAY['Bank Job 2023'], 'easy', 'Bank Job', 'Set B', 'demo'),
    ('20000000-0000-4000-8000-000000000004',
     '10000000-0000-4000-8000-000000000004',
     'একটি সংখ্যার ২৫% কত?', 'সংখ্যাটির ১/২', 'সংখ্যাটির ১/৩', 'সংখ্যাটির ১/৪', 'সংখ্যাটির ১/৫',
     'C', '২৫% = ২৫/১০০ = ১/৪।', ARRAY['SSC 2024'], 'easy', 'SSC গণিত', 'Set A', 'demo')
ON CONFLICT (id) DO NOTHING;

-- 3. Exams Table
CREATE TABLE exams (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title VARCHAR(255) NOT NULL,
    topic_id UUID REFERENCES topics(id) ON DELETE SET NULL,
    total_marks DECIMAL(6, 2) NOT NULL,
    pass_mark DECIMAL(6, 2) NOT NULL DEFAULT 0,
    negative_marking_per_wrong DECIMAL(4, 2) NOT NULL DEFAULT 0.25,
    duration_minutes INT NOT NULL,
    is_live BOOLEAN NOT NULL DEFAULT FALSE,
    starts_at TIMESTAMP WITH TIME ZONE,
    ends_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_exams_is_live ON exams(is_live, starts_at);

-- Demo scheduled exam
INSERT INTO exams (
    id, title, topic_id, total_marks, negative_marking_per_wrong,
    duration_minutes, is_live, starts_at, ends_at
) VALUES (
    '30000000-0000-4000-8000-000000000001',
    'ডেমো BCS প্রিলিমিনারি মডেল টেস্ট',
    (SELECT id FROM topics WHERE name = 'BCS' LIMIT 1),
    4, 0.25, 10, true, NOW(), NOW() + INTERVAL '30 days'
)
ON CONFLICT (id) DO NOTHING;

-- 4. Exam Questions Junction Table
CREATE TABLE exam_questions (
    exam_id UUID NOT NULL REFERENCES exams(id) ON DELETE CASCADE,
    question_id UUID NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
    PRIMARY KEY (exam_id, question_id)
);

CREATE INDEX idx_exam_questions_question_id ON exam_questions(question_id);

INSERT INTO exam_questions (exam_id, question_id) VALUES
    ('30000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001'),
    ('30000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000002'),
    ('30000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000003'),
    ('30000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000004')
ON CONFLICT DO NOTHING;

-- 5. User Exam Attempts (History and Persistent Analytics)
CREATE TABLE user_exam_attempts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL, -- Ties directly to user profiles (UUID)
    exam_id UUID NOT NULL REFERENCES exams(id) ON DELETE CASCADE,
    score DECIMAL(6, 2) NOT NULL,
    correct_count INT NOT NULL,
    wrong_count INT NOT NULL,
    rank INT DEFAULT NULL,
    submitted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_user_exam_attempts_user_id ON user_exam_attempts(user_id);
-- Compound Index covering scores and time - ensures rapid pagination of high-scores fallback directly in DB
CREATE INDEX idx_attempts_leaderboard_fallback ON user_exam_attempts(exam_id, score DESC, submitted_at ASC);

-- Persistent application users
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    phone_number VARCHAR(30) UNIQUE,
    email VARCHAR(255) UNIQUE,
    display_name VARCHAR(255) NOT NULL DEFAULT 'Biddyan User',
    password_hash TEXT,
    role VARCHAR(30) NOT NULL DEFAULT 'user',
    profile_image_url TEXT,
    preparation_categories TEXT[] NOT NULL DEFAULT '{}',
    notifications_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    preferred_language VARCHAR(30) NOT NULL DEFAULT 'বাংলা',
    institution_type VARCHAR(20),
    institution_name VARCHAR(180),
    location VARCHAR(180),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    category VARCHAR(50) NOT NULL DEFAULT 'সাধারণ',
    target_category TEXT,
    button_label TEXT,
    button_url TEXT,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_notifications_created_at
    ON notifications(created_at DESC);

ALTER TABLE exams ADD COLUMN IF NOT EXISTS created_by UUID REFERENCES users(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS idx_exams_created_by ON exams(created_by);

CREATE TABLE exam_batches (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL,
    exam_type VARCHAR(100) NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    short_description TEXT NOT NULL DEFAULT '',
    image_url TEXT,
    price NUMERIC(10, 2) NOT NULL DEFAULT 0 CHECK (price >= 0),
    original_price NUMERIC(10, 2) CHECK (original_price IS NULL OR original_price >= price),
    exam_count_override INTEGER CHECK (exam_count_override IS NULL OR exam_count_override >= 0),
    enrolled_count_override INTEGER CHECK (enrolled_count_override IS NULL OR enrolled_count_override >= 0),
    batch_question_type VARCHAR(16) CHECK (batch_question_type IS NULL OR batch_question_type IN ('mcq', 'written', 'both')),
    demo_exam_ids UUID[] NOT NULL DEFAULT '{}',
    sort_order INTEGER NOT NULL DEFAULT 0,
    is_published BOOLEAN NOT NULL DEFAULT TRUE,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE TABLE exam_batch_exams (
    batch_id UUID NOT NULL REFERENCES exam_batches(id) ON DELETE CASCADE,
    exam_id UUID NOT NULL REFERENCES exams(id) ON DELETE CASCADE,
    title VARCHAR(255),
    group_name VARCHAR(100),
    starts_at TIMESTAMP WITH TIME ZONE,
    ends_at TIMESTAMP WITH TIME ZONE,
    PRIMARY KEY (batch_id, exam_id),
    CHECK (ends_at > starts_at)
);

CREATE INDEX idx_exam_batch_exams_schedule ON exam_batch_exams(starts_at, ends_at);

CREATE TABLE exam_batch_enrollments (
    batch_id UUID NOT NULL REFERENCES exam_batches(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    enrolled_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    PRIMARY KEY (batch_id, user_id)
);

CREATE INDEX idx_exam_batch_enrollments_user ON exam_batch_enrollments(user_id, enrolled_at DESC);

CREATE TABLE exam_batch_payment_requests (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    batch_id UUID NOT NULL REFERENCES exam_batches(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    provider VARCHAR(16) NOT NULL CHECK (provider IN ('bkash', 'nagad', 'rocket')),
    receiver_number VARCHAR(20) NOT NULL DEFAULT '01301051585',
    pay_type VARCHAR(20) NOT NULL DEFAULT 'send_money' CHECK (pay_type = 'send_money'),
    amount NUMERIC(10, 2) NOT NULL CHECK (amount > 0),
    paid_from_number VARCHAR(20) NOT NULL,
    transaction_id VARCHAR(64) NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'approved', 'failed')),
    review_note TEXT,
    reviewed_by UUID REFERENCES users(id) ON DELETE SET NULL,
    reviewed_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX idx_exam_batch_payment_transaction
    ON exam_batch_payment_requests (provider, UPPER(transaction_id));

CREATE UNIQUE INDEX idx_exam_batch_payment_one_pending
    ON exam_batch_payment_requests (batch_id, user_id)
    WHERE status = 'pending';

CREATE INDEX idx_exam_batch_payment_status_created
    ON exam_batch_payment_requests (status, created_at DESC);

-- 6. Persistent student study plans
CREATE TABLE study_plans (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    category VARCHAR(100) NOT NULL,
    subject VARCHAR(100) NOT NULL,
    duration_minutes INT NOT NULL DEFAULT 30 CHECK (duration_minutes BETWEEN 5 AND 600),
    scheduled_date DATE NOT NULL DEFAULT CURRENT_DATE,
    note TEXT NOT NULL DEFAULT '',
    completed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_study_plans_user_date
    ON study_plans(user_id, scheduled_date, created_at);

-- 7. User Answers (Granular item analysis)
CREATE TABLE user_answers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    attempt_id UUID NOT NULL REFERENCES user_exam_attempts(id) ON DELETE CASCADE,
    question_id UUID NOT NULL REFERENCES questions(id) ON DELETE CASCADE,
    selected_option CHAR(1) NOT NULL CHECK (selected_option IN ('A', 'B', 'C', 'D')),
    is_correct BOOLEAN NOT NULL
);

CREATE INDEX idx_user_answers_attempt_id ON user_answers(attempt_id);

-- 8. Admin-authored books, notes, and slides
CREATE TABLE book_documents (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title VARCHAR(255) NOT NULL,
    subtitle VARCHAR(500) NOT NULL DEFAULT '',
    book_type VARCHAR(16) NOT NULL
        CHECK (book_type IN ('book', 'notes', 'slides')),
    topic_id UUID NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
    brand_header VARCHAR(120) NOT NULL DEFAULT 'CUSTOM',
    logo_data_url TEXT,
    content JSONB NOT NULL DEFAULT '{"pages":[{"blocks":[]}]}',
    is_published BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_book_documents_published_topic
    ON book_documents(topic_id, updated_at DESC)
    WHERE is_published = TRUE;

CREATE INDEX idx_book_documents_updated_at
    ON book_documents(updated_at DESC);

CREATE TABLE viva_interviews (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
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
    subcategory TEXT CHECK (subcategory IS NULL OR subcategory IN (
        'administration',
        'foreign_service',
        'police',
        'customs',
        'health',
        'teacher',
        'other'
    )),
    candidate_gender TEXT NOT NULL DEFAULT 'male'
        CHECK (candidate_gender IN ('male', 'female')),
    summary TEXT NOT NULL DEFAULT '',
    interview_date DATE NOT NULL,
    turns JSONB NOT NULL CHECK (jsonb_typeof(turns) = 'array'),
    is_published BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_viva_interviews_published_date
    ON viva_interviews(interview_date DESC)
    WHERE is_published = TRUE;

CREATE INDEX idx_viva_interviews_category
    ON viva_interviews(category);

CREATE INDEX idx_viva_interviews_subcategory
    ON viva_interviews(subcategory);

CREATE TABLE map_questions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    country_code CHAR(2) NOT NULL CHECK (country_code ~ '^[A-Z]{2}$'),
    country_name TEXT NOT NULL,
    subtopic TEXT NOT NULL,
    question TEXT NOT NULL,
    answer TEXT NOT NULL,
    explanation TEXT NOT NULL DEFAULT '',
    is_published BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_map_questions_country_topic
    ON map_questions(country_code, subtopic);

CREATE INDEX idx_map_questions_published
    ON map_questions(country_code, created_at DESC)
    WHERE is_published = TRUE;

CREATE TABLE learning_content (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    kind TEXT NOT NULL CHECK (kind IN (
        'current_affair',
        'grammar',
        'photo_card',
        'math_trick',
        'vocabulary',
        'english_booster',
        'translation'
    )),
    topic TEXT NOT NULL,
    subtopic TEXT NOT NULL DEFAULT '',
    title TEXT NOT NULL,
    summary TEXT NOT NULL DEFAULT '',
    content TEXT NOT NULL,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    image_url TEXT,
    image_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
    published_at DATE NOT NULL DEFAULT CURRENT_DATE,
    is_published BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_learning_content_kind_topic_date
    ON learning_content(kind, topic, published_at DESC)
    WHERE is_published = TRUE;

CREATE INDEX idx_learning_content_subtopic
    ON learning_content(kind, topic, subtopic);

CREATE TABLE learning_content_topics (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    kind TEXT NOT NULL CHECK (kind IN (
        'current_affair',
        'grammar',
        'photo_card',
        'math_trick',
        'vocabulary',
        'english_booster',
        'translation'
    )),
    name TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (kind, name)
);

CREATE TABLE user_bookmarks (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    item_type TEXT NOT NULL CHECK (item_type IN ('question', 'learning_content')),
    item_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, item_type, item_id)
);

CREATE INDEX idx_user_bookmarks_user_type_created
    ON user_bookmarks(user_id, item_type, created_at DESC);

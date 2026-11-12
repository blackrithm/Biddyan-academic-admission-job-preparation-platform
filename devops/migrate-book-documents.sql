CREATE TABLE IF NOT EXISTS book_documents (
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

CREATE INDEX IF NOT EXISTS idx_book_documents_published_topic
    ON book_documents(topic_id, updated_at DESC)
    WHERE is_published = TRUE;

CREATE INDEX IF NOT EXISTS idx_book_documents_updated_at
    ON book_documents(updated_at DESC);
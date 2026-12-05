import { Request, Response } from 'express';
import fs from 'fs';
import path from 'path';
import multer from 'multer';
import { pool } from '../config/db';

const uploadDirectory = path.resolve(process.cwd(), 'uploads');
fs.mkdirSync(uploadDirectory, { recursive: true });

export const learningImageUpload = multer({
  storage: multer.diskStorage({
    destination: uploadDirectory,
    filename: (_req, file, callback) => {
      const extension = path.extname(file.originalname).toLowerCase();
      callback(null, `${Date.now()}-${Math.random().toString(36).slice(2)}${extension}`);
    },
  }),
  limits: { fileSize: 8 * 1024 * 1024, files: 20 },
  fileFilter: (_req, file, callback) => {
    const extension = path.extname(file.originalname).toLowerCase();
    if (!['.jpg', '.jpeg', '.png'].includes(extension) || !file.mimetype.startsWith('image/')) {
      callback(new Error('শুধু JPG, JPEG অথবা PNG image upload করা যাবে'));
      return;
    }
    callback(null, true);
  },
});

const kinds = new Set([
  'current_affair',
  'grammar',
  'photo_card',
  'math_trick',
  'vocabulary',
  'english_booster',
  'translation',
]);

function parseContent(body: Record<string, unknown>) {
  const kind = typeof body.kind === 'string' ? body.kind : '';
  const topic = typeof body.topic === 'string' ? body.topic.trim() : '';
  const subtopic = typeof body.subtopic === 'string' ? body.subtopic.trim() : '';
  const title = typeof body.title === 'string' ? body.title.trim() : '';
  const summary = typeof body.summary === 'string' ? body.summary.trim() : '';
  const content = typeof body.content === 'string' ? body.content.trim() : '';
  const imageUrl = typeof body.imageUrl === 'string' ? body.imageUrl.trim() : null;
  let rawImageUrls = body.imageUrls;
  const hasImageUrls = rawImageUrls !== undefined;
  if (typeof rawImageUrls === 'string') {
    try {
      rawImageUrls = JSON.parse(rawImageUrls);
    } catch {
      rawImageUrls = [];
    }
  }
  const imageUrls = Array.isArray(rawImageUrls)
    ? rawImageUrls.filter((url): url is string => typeof url === 'string' && url.trim().length > 0)
        .map((url) => url.trim())
    : imageUrl
        ? [imageUrl]
        : [];
  const primaryImageUrl = imageUrl || imageUrls[0] || null;
  let metadataValue = body.metadata;
  if (typeof metadataValue === 'string') {
    try {
      metadataValue = JSON.parse(metadataValue);
    } catch {
      metadataValue = {};
    }
  }
  const rawMetadata = metadataValue && typeof metadataValue === 'object' && !Array.isArray(metadataValue)
    ? metadataValue as Record<string, unknown>
    : {};
  const metadata = Object.fromEntries(
    Object.entries(rawMetadata)
      .filter((entry): entry is [string, string] => typeof entry[1] === 'string')
      .map(([key, value]) => [key, value.trim()]),
  );
  const publishedAt = typeof body.publishedAt === 'string' && body.publishedAt
    ? body.publishedAt
    : new Date().toISOString().slice(0, 10);

  if (!kinds.has(kind)) return { error: 'অবৈধ content type' };
  if (!topic || !title || !content) return { error: 'topic, title ও content আবশ্যক' };
  if (!/^\d{4}-\d{2}-\d{2}$/.test(publishedAt)) {
    return { error: 'publishedAt YYYY-MM-DD format-এ দিতে হবে' };
  }
  return { value: { kind, topic, subtopic, title, summary, content, metadata, imageUrl: primaryImageUrl, imageUrls, hasImageUrls, publishedAt } };
}

function uploadedFiles(req: Request): Express.Multer.File[] {
  if (Array.isArray(req.files)) return req.files;
  const files = req.files as Record<string, Express.Multer.File[]> | undefined;
  return [...(files?.image ?? []), ...(files?.images ?? [])];
}

function removeUploadedFiles(files: Express.Multer.File[]) {
  for (const file of files) fs.unlink(file.path, () => {});
}

function removeStoredImages(urls: Array<string | null | undefined>) {
  for (const imageUrl of new Set(urls.filter((url): url is string => !!url))) {
    if (!imageUrl.startsWith('/uploads/')) continue;
    const filePath = path.resolve(process.cwd(), imageUrl.replace(/^\/+/, ''));
    if (filePath.startsWith(`${uploadDirectory}${path.sep}`)) {
      fs.unlink(filePath, () => {});
    }
  }
}

export class LearningContentController {
  static async list(req: Request, res: Response) {
    const kind = typeof req.query.kind === 'string' ? req.query.kind : null;
    const topic = typeof req.query.topic === 'string' ? req.query.topic : null;
    const subtopic = typeof req.query.subtopic === 'string' ? req.query.subtopic : null;
    const dateFrom = typeof req.query.dateFrom === 'string' ? req.query.dateFrom : null;
    const dateTo = typeof req.query.dateTo === 'string' ? req.query.dateTo : null;
    const search = typeof req.query.search === 'string' && req.query.search.trim()
      ? `%${req.query.search.trim()}%`
      : null;

    try {
      const result = await pool.query(
        `SELECT id, kind, topic, subtopic, title, summary, content, metadata,
          image_url AS "imageUrl", image_urls AS "imageUrls",
          published_at::text AS "publishedAt"
         FROM learning_content
         WHERE is_published = TRUE
           AND ($1::text IS NULL OR kind = $1)
           AND ($2::text IS NULL OR topic = $2)
           AND ($3::text IS NULL OR subtopic = $3)
           AND ($4::date IS NULL OR published_at >= $4::date)
           AND ($5::date IS NULL OR published_at <= $5::date)
           AND ($6::text IS NULL OR title ILIKE $6 OR summary ILIKE $6 OR content ILIKE $6 OR topic ILIKE $6 OR subtopic ILIKE $6)
         ORDER BY published_at DESC, created_at DESC;`,
        [kind, topic, subtopic, dateFrom, dateTo, search],
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing learning content:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async detail(req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT id, kind, topic, subtopic, title, summary, content, metadata,
          image_url AS "imageUrl", image_urls AS "imageUrls",
          published_at::text AS "publishedAt"
         FROM learning_content
         WHERE id = $1 AND is_published = TRUE;`,
        [req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'content পাওয়া যায়নি' });
      }
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error loading learning content:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async listAdmin(req: Request, res: Response) {
    const kind = typeof req.query.kind === 'string' ? req.query.kind : null;
    try {
      const result = await pool.query(
        `SELECT id, kind, topic, subtopic, title, summary, content, metadata,
          image_url AS "imageUrl", image_urls AS "imageUrls",
          published_at::text AS "publishedAt",
                is_published AS "isPublished"
         FROM learning_content
         WHERE ($1::text IS NULL OR kind = $1)
         ORDER BY kind, topic, published_at DESC, created_at DESC;`,
        [kind],
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing learning content for admin:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async listTopics(req: Request, res: Response) {
    const kind = typeof req.query.kind === 'string' ? req.query.kind : '';
    if (!kinds.has(kind)) return res.status(400).json({ error: 'অবৈধ content type' });
    try {
      const result = await pool.query(
        'SELECT name FROM learning_content_topics WHERE kind = $1 ORDER BY name;',
        [kind],
      );
      return res.status(200).json(result.rows.map((row) => row.name));
    } catch (error: any) {
      console.error('Error listing learning content topics:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async createTopic(req: Request, res: Response) {
    const kind = typeof req.body.kind === 'string' ? req.body.kind : '';
    const name = typeof req.body.name === 'string' ? req.body.name.trim() : '';
    if (!kinds.has(kind)) return res.status(400).json({ error: 'অবৈধ content type' });
    if (!name || name.length > 120) {
      return res.status(400).json({ error: 'topic ১ থেকে ১২০ অক্ষরের মধ্যে হতে হবে' });
    }
    try {
      const result = await pool.query(
        `INSERT INTO learning_content_topics (kind, name)
         VALUES ($1, $2)
         ON CONFLICT (kind, name) DO UPDATE SET name = EXCLUDED.name
         RETURNING name;`,
        [kind, name],
      );
      return res.status(201).json({ name: result.rows[0].name });
    } catch (error: any) {
      console.error('Error creating learning content topic:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async bulkSave(req: Request, res: Response) {
    const kind = typeof req.body.kind === 'string' ? req.body.kind : '';
    const topic = typeof req.body.topic === 'string' ? req.body.topic.trim() : '';
    const items = req.body.items;
    const files = uploadedFiles(req);
    const totalBytes = files.reduce((total, file) => total + file.size, 0);
    if (files.length > 20 || totalBytes > 32 * 1024 * 1024) {
      removeUploadedFiles(files);
      return res.status(400).json({ error: 'সর্বোচ্চ ২০টি ছবি এবং মোট ৩২ MB upload করুন' });
    }
    if (files.length > 0 && kind !== 'photo_card') {
      removeUploadedFiles(files);
      return res.status(400).json({ error: 'শুধু Photo Card bulk upload-এ ছবি সংযুক্ত করা যাবে' });
    }
    if (files.length > 0 && files.length !== (Array.isArray(items) ? items.length : 0)) {
      removeUploadedFiles(files);
      return res.status(400).json({ error: 'প্রতিটি Photo Card item-এর জন্য একটি ছবি নির্বাচন করুন' });
    }
    if (!kinds.has(kind)) {
      removeUploadedFiles(files);
      return res.status(400).json({ error: 'অবৈধ content type' });
    }
    if (!topic) {
      removeUploadedFiles(files);
      return res.status(400).json({ error: 'একটি topic নির্বাচন বা তৈরি করুন' });
    }
    if (!Array.isArray(items) || items.length === 0 || items.length > 1500) {
      removeUploadedFiles(files);
      return res.status(400).json({ error: '১ থেকে ১৫০০টি item upload করুন' });
    }

    const parsedItems = items.map((item: unknown, index: number) => {
      if (!item || typeof item !== 'object' || Array.isArray(item)) {
        return { error: `Row ${index + 1}: JSON object হতে হবে` };
      }
      const parsed = parseContent({
        ...(item as Record<string, unknown>),
        kind,
        topic,
      });
      if ('error' in parsed) return { error: `Row ${index + 1}: ${parsed.error}` };
      const fileUrl = files[index] ? `/uploads/${files[index].filename}` : null;
      const imageUrls = fileUrl
        ? [...parsed.value.imageUrls, fileUrl]
        : parsed.value.imageUrls;
      if (kind === 'photo_card' && imageUrls.length === 0) {
        return { error: `Row ${index + 1}: JPG বা PNG image নির্বাচন করুন` };
      }
      return {
        value: {
          ...parsed.value,
          imageUrl: imageUrls[0] || parsed.value.imageUrl || null,
          imageUrls,
        },
      };
    });
    const invalidIndex = parsedItems.findIndex((item) => 'error' in item);
    if (invalidIndex !== -1) {
      removeUploadedFiles(files);
      return res.status(400).json({ error: parsedItems[invalidIndex].error });
    }

    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const saved = [];
      for (const parsed of parsedItems) {
        if ('error' in parsed) continue;
        const content = parsed.value;
        const result = await client.query(
          `INSERT INTO learning_content
             (kind, topic, subtopic, title, summary, content, metadata, image_url, image_urls, published_at)
           VALUES ($1, $2, $3, $4, $5, $6, $7::jsonb, $8, $9::jsonb, $10)
           RETURNING id, kind, topic, subtopic, title, summary, content, metadata,
                     image_url AS "imageUrl", image_urls AS "imageUrls",
                     published_at::text AS "publishedAt";`,
          [content.kind, content.topic, content.subtopic, content.title, content.summary,
            content.content, JSON.stringify(content.metadata), content.imageUrl,
            JSON.stringify(content.imageUrls), content.publishedAt],
        );
        saved.push(result.rows[0]);
      }
      await client.query(
        `INSERT INTO learning_content_topics (kind, name)
         VALUES ($1, $2) ON CONFLICT (kind, name) DO NOTHING;`,
        [kind, topic],
      );
      await client.query('COMMIT');
      return res.status(201).json({ saved });
    } catch (error: any) {
      await client.query('ROLLBACK');
      removeUploadedFiles(files);
      console.error('Error bulk saving learning content:', error);
      return res.status(500).json({ error: error.message });
    } finally {
      client.release();
    }
  }

  static async save(req: Request, res: Response) {
    const files = uploadedFiles(req);
    const totalBytes = files.reduce((total, file) => total + file.size, 0);
    if (files.length > 20 || totalBytes > 32 * 1024 * 1024) {
      removeUploadedFiles(files);
      return res.status(400).json({ error: 'সর্বোচ্চ ২০টি ছবি এবং মোট ৩২ MB upload করুন' });
    }
    const parsed = parseContent(req.body as Record<string, unknown>);
    if ('error' in parsed) {
      removeUploadedFiles(files);
      return res.status(400).json({ error: parsed.error });
    }
    const content = parsed.value;
    const id = typeof req.body.id === 'string' ? req.body.id : '';
    const uploadedUrls = files.map((file) => `/uploads/${file.filename}`);
    const imageUrls = content.hasImageUrls
      ? [...content.imageUrls, ...uploadedUrls]
      : uploadedUrls.length > 0
          ? uploadedUrls
          : content.imageUrls;
    const imageUrl = imageUrls[0] || content.imageUrl || null;
    if (content.kind === 'photo_card' && imageUrls.length === 0) {
      removeUploadedFiles(files);
      return res.status(400).json({ error: 'Photo Card-এর জন্য অন্তত একটি ছবি নির্বাচন করুন' });
    }

    try {
      if (id) {
        const result = await pool.query(
          `UPDATE learning_content
           SET kind = $1, topic = $2, subtopic = $3, title = $4,
               summary = $5, content = $6, metadata = $7::jsonb,
               image_url = COALESCE($8, image_url),
               image_urls = CASE
                 WHEN $11::jsonb IS NOT NULL THEN
                   CASE WHEN $10::jsonb IS NOT NULL THEN $11::jsonb || $10::jsonb
                        ELSE $11::jsonb END
                 WHEN $10::jsonb IS NOT NULL THEN COALESCE(image_urls, '[]'::jsonb) || $10::jsonb
                 ELSE image_urls
               END,
               published_at = $9,
               updated_at = NOW()
           WHERE id = $12
           RETURNING id, kind, topic, subtopic, title, summary, content, metadata,
                     image_url AS "imageUrl", image_urls AS "imageUrls",
                     published_at::text AS "publishedAt";`,
          [content.kind, content.topic, content.subtopic, content.title, content.summary,
            content.content, JSON.stringify(content.metadata), imageUrl, content.publishedAt,
            uploadedUrls.length > 0 ? JSON.stringify(uploadedUrls) : null,
            content.hasImageUrls
              ? JSON.stringify(content.imageUrls)
              : null,
            id],
        );
        if (result.rows.length === 0) {
          removeUploadedFiles(files);
          return res.status(404).json({ error: 'content পাওয়া যায়নি' });
        }
        return res.status(200).json(result.rows[0]);
      }

      const result = await pool.query(
        `INSERT INTO learning_content
           (kind, topic, subtopic, title, summary, content, metadata, image_url, image_urls, published_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7::jsonb, $8, $9::jsonb, $10)
         RETURNING id, kind, topic, subtopic, title, summary, content, metadata,
                   image_url AS "imageUrl", image_urls AS "imageUrls",
                   published_at::text AS "publishedAt";`,
        [content.kind, content.topic, content.subtopic, content.title, content.summary,
          content.content, JSON.stringify(content.metadata), imageUrl,
          JSON.stringify(imageUrls), content.publishedAt],
      );
      return res.status(201).json(result.rows[0]);
    } catch (error: any) {
      removeUploadedFiles(files);
      console.error('Error saving learning content:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async remove(req: Request, res: Response) {
    try {
      const result = await pool.query(
        'DELETE FROM learning_content WHERE id = $1 RETURNING image_url AS "imageUrl", image_urls AS "imageUrls";',
        [req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'content পাওয়া যায়নি' });
      }
      removeStoredImages([
        result.rows[0].imageUrl as string | null,
        ...((result.rows[0].imageUrls as string[] | null) ?? []),
      ]);
      return res.status(200).json({ message: 'content মুছে ফেলা হয়েছে' });
    } catch (error: any) {
      console.error('Error deleting learning content:', error);
      return res.status(500).json({ error: error.message });
    }
  }
}
import { Request, Response } from 'express';
import { pool } from '../config/db';

const documentLimitBytes = 7 * 1024 * 1024;
const bookTypes = new Set(['book', 'notes', 'slides']);

function validateBook(body: Record<string, unknown>): string | null {
  const title = typeof body.title === 'string' ? body.title.trim() : '';
  const topicId = typeof body.topic_id === 'string' ? body.topic_id : '';
  const type = typeof body.book_type === 'string' ? body.book_type : '';
  const content = body.content;

  if (!title) return 'শিরোনাম আবশ্যক';
  if (!topicId) return 'একটি topic নির্বাচন করুন';
  if (!bookTypes.has(type)) return 'Book type must be book, notes or slides';
  if (!content || typeof content !== 'object' || Array.isArray(content)) {
    return 'Document content is required';
  }
  if (Buffer.byteLength(JSON.stringify(body), 'utf8') > documentLimitBytes) {
    return 'বইয়ের content সর্বোচ্চ ৭ MB হতে পারবে';
  }

  const pages = (content as { pages?: unknown }).pages;
  if (!Array.isArray(pages) || pages.length === 0 || pages.length > 200) {
    return 'বইয়ে ১ থেকে ২০০টি page থাকতে হবে';
  }
  return null;
}

export class BookController {
  static async listPublished(_req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT b.id, b.title, b.subtitle, b.book_type, b.topic_id,
                t.name AS topic_name, b.updated_at
         FROM book_documents b
         JOIN topics t ON t.id = b.topic_id
         WHERE b.is_published = TRUE
         ORDER BY b.updated_at DESC;`,
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing published books:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async getPublished(req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT b.*, t.name AS topic_name
         FROM book_documents b
         JOIN topics t ON t.id = b.topic_id
         WHERE b.id = $1 AND b.is_published = TRUE;`,
        [req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'বইটি পাওয়া যায়নি' });
      }
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error loading published book:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async listAdmin(_req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT b.id, b.title, b.subtitle, b.book_type, b.topic_id,
                t.name AS topic_name, b.is_published, b.updated_at
         FROM book_documents b
         JOIN topics t ON t.id = b.topic_id
         ORDER BY b.updated_at DESC;`,
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing books for admin:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async getAdmin(req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT b.*, t.name AS topic_name
         FROM book_documents b
         JOIN topics t ON t.id = b.topic_id
         WHERE b.id = $1;`,
        [req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'বইটি পাওয়া যায়নি' });
      }
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error loading book for admin:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async create(req: Request, res: Response) {
    const invalid = validateBook(req.body);
    if (invalid) return res.status(400).json({ error: invalid });

    const { title, subtitle, book_type, topic_id, brand_header, logo_data_url, content } = req.body;
    try {
      const result = await pool.query(
        `INSERT INTO book_documents
           (title, subtitle, book_type, topic_id, brand_header, logo_data_url, content, is_published)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
         RETURNING *;`,
        [
          title.trim(),
          typeof subtitle === 'string' ? subtitle.trim() : '',
          book_type,
          topic_id,
          typeof brand_header === 'string' ? brand_header.trim() : 'CUSTOM',
          typeof logo_data_url === 'string' ? logo_data_url : null,
          content,
          req.body.is_published === true,
        ],
      );
      return res.status(201).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error creating book:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async update(req: Request, res: Response) {
    const invalid = validateBook(req.body);
    if (invalid) return res.status(400).json({ error: invalid });

    const { title, subtitle, book_type, topic_id, brand_header, logo_data_url, content } = req.body;
    try {
      const result = await pool.query(
        `UPDATE book_documents
         SET title = $1, subtitle = $2, book_type = $3, topic_id = $4,
             brand_header = $5, logo_data_url = $6, content = $7,
             is_published = $8, updated_at = NOW()
         WHERE id = $9
         RETURNING *;`,
        [
          title.trim(),
          typeof subtitle === 'string' ? subtitle.trim() : '',
          book_type,
          topic_id,
          typeof brand_header === 'string' ? brand_header.trim() : 'CUSTOM',
          typeof logo_data_url === 'string' ? logo_data_url : null,
          content,
          req.body.is_published === true,
          req.params.id,
        ],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'বইটি পাওয়া যায়নি' });
      }
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error updating book:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async remove(req: Request, res: Response) {
    try {
      const result = await pool.query(
        'DELETE FROM book_documents WHERE id = $1 RETURNING id;',
        [req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'বইটি পাওয়া যায়নি' });
      }
      return res.status(200).json({ message: 'বইটি মুছে ফেলা হয়েছে' });
    } catch (error: any) {
      console.error('Error deleting book:', error);
      return res.status(500).json({ error: error.message });
    }
  }
}
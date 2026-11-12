import { Request, Response } from 'express';
import { pool } from '../config/db';

type MapQuestionInput = {
  id?: string;
  subtopic: string;
  question: string;
  answer: string;
  explanation: string;
};

function parseMapBatch(body: Record<string, unknown>) {
  const countryCode = typeof body.countryCode === 'string'
    ? body.countryCode.trim().toUpperCase()
    : '';
  const country = typeof body.country === 'string' ? body.country.trim() : '';
  const questions = body.questions;

  if (!/^[A-Z]{2}$/.test(countryCode) || !country) {
    return { error: 'countryCode ও country দিতে হবে' };
  }
  if (!Array.isArray(questions) || questions.length === 0 || questions.length > 200) {
    return { error: 'questions-এ ১ থেকে ২০০টি item দিতে হবে' };
  }

  const normalized: MapQuestionInput[] = [];
  for (const raw of questions) {
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
      return { error: 'প্রতিটি question একটি JSON object হতে হবে' };
    }
    const item = raw as Record<string, unknown>;
    const subtopic = typeof item.subtopic === 'string' ? item.subtopic.trim() : '';
    const question = typeof item.question === 'string' ? item.question.trim() : '';
    const answer = typeof item.answer === 'string' ? item.answer.trim() : '';
    const explanation = typeof item.explanation === 'string' ? item.explanation.trim() : '';
    const id = typeof item.id === 'string' && item.id.trim() ? item.id.trim() : undefined;
    if (!subtopic || !question || !answer) {
      return { error: 'প্রতিটি item-এ subtopic, question ও answer আবশ্যক' };
    }
    normalized.push({ id, subtopic, question, answer, explanation });
  }

  return { value: { countryCode, country, questions: normalized } };
}

export class MapQuestionController {
  static async list(req: Request, res: Response) {
    const countryCode = typeof req.query.countryCode === 'string'
      ? req.query.countryCode.toUpperCase()
      : null;
    const subtopic = typeof req.query.subtopic === 'string' ? req.query.subtopic : null;
    const search = typeof req.query.search === 'string' && req.query.search.trim()
      ? `%${req.query.search.trim()}%`
      : null;

    try {
      const result = await pool.query(
        `SELECT id, country_code AS "countryCode", country_name AS country,
                subtopic, question, answer, explanation
         FROM map_questions
         WHERE is_published = TRUE
           AND ($1::text IS NULL OR country_code = $1)
           AND ($2::text IS NULL OR subtopic = $2)
           AND ($3::text IS NULL OR subtopic ILIKE $3 OR question ILIKE $3 OR answer ILIKE $3 OR explanation ILIKE $3)
         ORDER BY country_name, subtopic, created_at, id;`,
        [countryCode, subtopic, search],
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing map questions:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async subtopics(req: Request, res: Response) {
    const countryCode = typeof req.query.countryCode === 'string'
      ? req.query.countryCode.toUpperCase()
      : '';
    if (!/^[A-Z]{2}$/.test(countryCode)) {
      return res.status(400).json({ error: 'সঠিক countryCode দিতে হবে' });
    }

    try {
      const result = await pool.query(
        `SELECT DISTINCT subtopic
         FROM map_questions
         WHERE country_code = $1 AND is_published = TRUE
         ORDER BY subtopic;`,
        [countryCode],
      );
      return res.status(200).json(result.rows.map((row) => row.subtopic));
    } catch (error: any) {
      console.error('Error listing map subtopics:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async listAdmin(_req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT id, country_code AS "countryCode", country_name AS country,
                subtopic, question, answer, explanation, is_published AS "isPublished"
         FROM map_questions
         ORDER BY country_name, subtopic, created_at DESC;`,
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing map questions for admin:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async saveBatch(req: Request, res: Response) {
    const parsed = parseMapBatch(req.body as Record<string, unknown>);
    if ('error' in parsed) return res.status(400).json({ error: parsed.error });
    const batch = parsed.value;
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const saved = [];
      for (const item of batch.questions) {
        const values = [
          batch.countryCode,
          batch.country,
          item.subtopic,
          item.question,
          item.answer,
          item.explanation,
        ];
        const result = item.id
          ? await client.query(
              `UPDATE map_questions
               SET country_code = $1, country_name = $2, subtopic = $3,
                   question = $4, answer = $5, explanation = $6,
                   updated_at = NOW()
               WHERE id = $7
               RETURNING id, country_code AS "countryCode", country_name AS country,
                         subtopic, question, answer, explanation;`,
              [...values, item.id],
            )
          : await client.query(
              `INSERT INTO map_questions
                 (country_code, country_name, subtopic, question, answer, explanation)
               VALUES ($1, $2, $3, $4, $5, $6)
               RETURNING id, country_code AS "countryCode", country_name AS country,
                         subtopic, question, answer, explanation;`,
              values,
            );
        if (result.rows.length === 0) {
          throw new Error(`Map question not found: ${item.id}`);
        }
        saved.push(result.rows[0]);
      }
      await client.query('COMMIT');
      return res.status(200).json({ saved });
    } catch (error: any) {
      await client.query('ROLLBACK');
      console.error('Error saving map questions:', error);
      return res.status(400).json({ error: error.message });
    } finally {
      client.release();
    }
  }

  static async remove(req: Request, res: Response) {
    try {
      const result = await pool.query(
        'DELETE FROM map_questions WHERE id = $1 RETURNING id;',
        [req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'প্রশ্নটি পাওয়া যায়নি' });
      }
      return res.status(200).json({ message: 'প্রশ্নটি মুছে ফেলা হয়েছে' });
    } catch (error: any) {
      console.error('Error deleting map question:', error);
      return res.status(500).json({ error: error.message });
    }
  }
}
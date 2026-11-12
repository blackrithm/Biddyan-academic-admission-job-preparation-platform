import { Request, Response } from 'express';
import { pool } from '../config/db';

const categories = new Set([
  'bcs',
  'bank',
  'teacher_registration',
  'bar_council',
  'non_cadre',
  'government_job',
  'private_job',
]);
const bcsSubcategories = new Set([
  'administration',
  'foreign_service',
  'police',
  'customs',
  'health',
  'teacher',
  'other',
]);

type VivaTurn = {
  interviewer: string;
  question: string;
  answer: string;
};

function parseViva(body: Record<string, unknown>) {
  const title = typeof body.title === 'string' ? body.title.trim() : '';
  const category = typeof body.category === 'string' ? body.category : '';
  const candidateGender = typeof body.candidateGender === 'string'
    ? body.candidateGender
    : 'male';
  const subcategory = typeof body.subcategory === 'string' && body.subcategory
    ? body.subcategory
    : null;
  const summary = typeof body.summary === 'string' ? body.summary.trim() : '';
  const publishedAt = typeof body.publishedAt === 'string' ? body.publishedAt : '';
  const turns = body.turns;

  if (!title) return { error: 'ভাইভার শিরোনাম আবশ্যক' };
  if (!categories.has(category)) return { error: 'অবৈধ ভাইভা category' };
  if (!['male', 'female'].includes(candidateGender)) {
    return { error: 'candidateGender male অথবা female হতে হবে' };
  }
  if (subcategory && (!bcsSubcategories.has(subcategory) || category !== 'bcs')) {
    return { error: 'অবৈধ BCS subcategory' };
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(publishedAt) || Number.isNaN(Date.parse(`${publishedAt}T00:00:00Z`))) {
    return { error: 'publishedAt YYYY-MM-DD format-এ দিতে হবে' };
  }
  if (!Array.isArray(turns) || turns.length === 0 || turns.length > 100) {
    return { error: 'turns-এ ১ থেকে ১০০টি প্রশ্ন থাকতে হবে' };
  }

  const normalizedTurns: VivaTurn[] = [];
  for (const turn of turns) {
    if (!turn || typeof turn !== 'object' || Array.isArray(turn)) {
      return { error: 'প্রতিটি turn-এ interviewer, question ও answer দিতে হবে' };
    }
    const item = turn as Record<string, unknown>;
    const interviewer = typeof item.interviewer === 'string' ? item.interviewer.trim() : '';
    const question = typeof item.question === 'string' ? item.question.trim() : '';
    const answer = typeof item.answer === 'string' ? item.answer.trim() : '';
    if (!interviewer || !question || !answer) {
      return { error: 'প্রতিটি turn-এ interviewer, question ও answer দিতে হবে' };
    }
    normalizedTurns.push({ interviewer, question, answer });
  }

  return {
    value: {
      title,
      category,
      candidateGender,
      subcategory,
      summary,
      publishedAt,
      turns: normalizedTurns,
      isPublished: body.isPublished !== false,
    },
  };
}

export class VivaController {
  static async listAdmin(_req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT id, title, category, summary,
                interview_date::text AS "publishedAt",
                subcategory, candidate_gender AS "candidateGender",
                jsonb_array_length(turns) AS "turnCount",
                is_published AS "isPublished"
         FROM viva_interviews
         ORDER BY updated_at DESC;`,
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing Viva interviews for admin:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async getAdmin(req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT id, title, category, summary,
                interview_date::text AS "publishedAt", turns,
                subcategory, candidate_gender AS "candidateGender",
                is_published AS "isPublished"
         FROM viva_interviews
         WHERE id = $1;`,
        [req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'ভাইভাটি পাওয়া যায়নি' });
      }
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error loading Viva interview for admin:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async list(req: Request, res: Response) {
    const category = typeof req.query.category === 'string' ? req.query.category : null;
    const subcategory = typeof req.query.subcategory === 'string'
      ? req.query.subcategory
      : null;
    if (subcategory && !bcsSubcategories.has(subcategory)) {
      return res.status(400).json({ error: 'অবৈধ BCS subcategory' });
    }
    const search = typeof req.query.search === 'string' && req.query.search.trim()
      ? `%${req.query.search.trim()}%`
      : null;
    const dateFrom = typeof req.query.dateFrom === 'string' ? req.query.dateFrom : null;
    const dateTo = typeof req.query.dateTo === 'string' ? req.query.dateTo : null;

    try {
      const result = await pool.query(
        `SELECT id, title, category, summary,
                interview_date::text AS "publishedAt",
                subcategory, candidate_gender AS "candidateGender",
                jsonb_array_length(turns) AS "turnCount"
         FROM viva_interviews
         WHERE is_published = TRUE
           AND ($1::text IS NULL OR category = $1)
            AND ($2::text IS NULL OR subcategory = $2)
            AND ($3::text IS NULL OR title ILIKE $3 OR summary ILIKE $3)
            AND ($4::date IS NULL OR interview_date >= $4::date)
            AND ($5::date IS NULL OR interview_date <= $5::date)
         ORDER BY interview_date DESC, created_at DESC;`,
          [category, subcategory, search, dateFrom, dateTo],
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing viva interviews:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async get(req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT id, title, category, summary,
                interview_date::text AS "publishedAt", subcategory,
                candidate_gender AS "candidateGender", turns
         FROM viva_interviews
         WHERE id = $1 AND is_published = TRUE;`,
        [req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'ভাইভাটি পাওয়া যায়নি' });
      }
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error loading viva interview:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async create(req: Request, res: Response) {
    const parsed = parseViva(req.body as Record<string, unknown>);
    if ('error' in parsed) return res.status(400).json({ error: parsed.error });
    const viva = parsed.value;

    try {
      const result = await pool.query(
        `INSERT INTO viva_interviews
           (title, category, subcategory, candidate_gender, summary, interview_date, turns, is_published)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
         RETURNING id, title, category, summary,
                   subcategory, candidate_gender AS "candidateGender",
                   interview_date::text AS "publishedAt", turns;`,
        [viva.title, viva.category, viva.subcategory, viva.candidateGender, viva.summary, viva.publishedAt, JSON.stringify(viva.turns), viva.isPublished],
      );
      return res.status(201).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error creating viva interview:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async update(req: Request, res: Response) {
    const parsed = parseViva(req.body as Record<string, unknown>);
    if ('error' in parsed) return res.status(400).json({ error: parsed.error });
    const viva = parsed.value;

    try {
      const result = await pool.query(
        `UPDATE viva_interviews
         SET title = $1, category = $2, subcategory = $3, candidate_gender = $4,
           summary = $5, interview_date = $6, turns = $7,
           is_published = $8, updated_at = NOW()
         WHERE id = $9
         RETURNING id, title, category, summary,
               subcategory, candidate_gender AS "candidateGender",
               interview_date::text AS "publishedAt", turns;`,
        [viva.title, viva.category, viva.subcategory, viva.candidateGender, viva.summary, viva.publishedAt, JSON.stringify(viva.turns), viva.isPublished, req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'ভাইভাটি পাওয়া যায়নি' });
      }
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error updating viva interview:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async remove(req: Request, res: Response) {
    try {
      const result = await pool.query(
        'DELETE FROM viva_interviews WHERE id = $1 RETURNING id;',
        [req.params.id],
      );
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'ভাইভাটি পাওয়া যায়নি' });
      }
      return res.status(200).json({ message: 'ভাইভাটি মুছে ফেলা হয়েছে' });
    } catch (error: any) {
      console.error('Error deleting viva interview:', error);
      return res.status(500).json({ error: error.message });
    }
  }
}
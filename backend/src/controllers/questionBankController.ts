import { Request, Response } from 'express';
import { pool } from '../config/db';

type QuestionBankSetType = 'mcq' | 'written';

export class QuestionBankController {
  static async listSets(_req: Request, res: Response) {
    try {
      const result = await pool.query(`
        SELECT 'mcq'::text AS set_type,
           NULL::uuid AS set_id,
               question.topic_id,
               topic.name AS topic_name,
               question.question_set AS title,
               question.question_set,
               question.exam_type,
               COUNT(*)::int AS question_count,
               MIN(question.created_at) AS created_at
        FROM questions question
        JOIN topics topic ON topic.id = question.topic_id
        WHERE question.source = 'question-bank'
        GROUP BY question.topic_id, topic.name,
                 question.question_set, question.exam_type
        UNION ALL
        SELECT 'written'::text AS set_type,
           question_set.id AS set_id,
               question_set.topic_id,
               topic.name AS topic_name,
               COALESCE(NULLIF(question_set.title, ''), question_set.question_set, 'Written set') AS title,
               question_set.question_set,
               question_set.exam_type,
               COUNT(question.id)::int AS question_count,
               question_set.created_at
        FROM written_question_sets question_set
        JOIN topics topic ON topic.id = question_set.topic_id
        LEFT JOIN written_questions question ON question.set_id = question_set.id
        WHERE question_set.source = 'question-bank'
        GROUP BY question_set.id, topic.name
        ORDER BY created_at DESC;
      `);
      const rows = result.rows.map((row) => ({
        ...row,
        set_id: row.set_type === 'written'
          ? row.set_id
          : Buffer.from(JSON.stringify([
            row.topic_id,
            row.question_set,
            row.exam_type,
          ])).toString('base64url'),
      }));
      return res.status(200).json(rows);
    } catch (error: any) {
      console.error('Error listing question-bank sets:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async renameSet(req: Request, res: Response) {
    const { type, setId } = req.params;
    const title = typeof req.body.title === 'string' ? req.body.title.trim() : '';
    if (!title) return res.status(400).json({ error: 'Set name is required' });
    if (type !== 'mcq' && type !== 'written') {
      return res.status(400).json({ error: 'Invalid set type' });
    }

    try {
      if (type === 'written') {
        const result = await pool.query(`
          UPDATE written_question_sets
          SET title = $1, question_set = $1
          WHERE id = $2 AND source = 'question-bank'
          RETURNING id;
        `, [title, setId]);
        if (result.rows.length === 0) {
          return res.status(404).json({ error: 'Question-bank set not found' });
        }
        await pool.query(`
          UPDATE written_questions
          SET question_set = $1
          WHERE set_id = $2;
        `, [title, setId]);
        return res.status(200).json({ updated: true, id: setId, title });
      }

      const set = this._decodeMcqSetId(setId);
      if (!set) return res.status(400).json({ error: 'Invalid MCQ set id' });
      const result = await pool.query(`
        UPDATE questions
        SET question_set = $1
        WHERE topic_id = $2
          AND question_set IS NOT DISTINCT FROM $3
          AND exam_type IS NOT DISTINCT FROM $4
          AND source = 'question-bank'
        RETURNING id;
      `, [title, set.topicId, set.questionSet, set.examType]);
      if (result.rows.length === 0) {
        return res.status(404).json({ error: 'Question-bank set not found' });
      }
      return res.status(200).json({ updated: true, title, count: result.rows.length });
    } catch (error: any) {
      console.error('Error renaming question-bank set:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async deleteSet(req: Request, res: Response) {
    const { type, setId } = req.params;
    if (type !== 'mcq' && type !== 'written') {
      return res.status(400).json({ error: 'Invalid set type' });
    }

    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      if (type === 'written') {
        const set = await client.query(`
          SELECT id
          FROM written_question_sets
          WHERE id = $1 AND source = 'question-bank'
          FOR UPDATE;
        `, [setId]);
        if (set.rows.length === 0) {
          await client.query('ROLLBACK');
          return res.status(404).json({ error: 'Question-bank set not found' });
        }
        const questions = await client.query(
          'SELECT id FROM written_questions WHERE set_id = $1;',
          [setId],
        );
        const questionIds = questions.rows.map((row) => row.id);
        if (questionIds.length > 0) {
          const references = await client.query(`
            SELECT
              EXISTS (
                SELECT 1 FROM written_exam_answer_submissions
                WHERE question_id = ANY($1::uuid[])
              ) AS has_image_answers,
              EXISTS (
                SELECT 1
                FROM written_exam_submissions submission
                WHERE jsonb_typeof(submission.answers) = 'array'
                  AND EXISTS (
                    SELECT 1
                    FROM jsonb_array_elements(submission.answers) answer
                    WHERE answer->>'questionId' = ANY($2::text[])
                  )
              ) AS has_text_answers;
          `, [questionIds, questionIds.map(String)]);
          const reference = references.rows[0];
          if (reference.has_image_answers || reference.has_text_answers) {
            await client.query('ROLLBACK');
            return res.status(409).json({
              error: 'এই set-এর উত্তর জমা আছে; তাই set মুছে ফেলা যাবে না',
            });
          }
        }
        await client.query(
          'DELETE FROM written_question_sets WHERE id = $1;',
          [setId],
        );
        await client.query('COMMIT');
        return res.status(200).json({ deleted: true, id: setId });
      }

      const set = this._decodeMcqSetId(setId);
      if (!set) {
        await client.query('ROLLBACK');
        return res.status(400).json({ error: 'Invalid MCQ set id' });
      }
      const questions = await client.query(`
        SELECT id
        FROM questions
        WHERE topic_id = $1
          AND question_set IS NOT DISTINCT FROM $2
          AND exam_type IS NOT DISTINCT FROM $3
          AND source = 'question-bank'
        FOR UPDATE;
      `, [set.topicId, set.questionSet, set.examType]);
      if (questions.rows.length === 0) {
        await client.query('ROLLBACK');
        return res.status(404).json({ error: 'Question-bank set not found' });
      }
      const questionIds = questions.rows.map((row) => row.id);
      const references = await client.query(`
        SELECT
          EXISTS (
            SELECT 1 FROM exam_questions
            WHERE question_id = ANY($1::uuid[])
          ) AS has_exams,
          EXISTS (
            SELECT 1 FROM user_answers
            WHERE question_id = ANY($1::uuid[])
          ) AS has_answers;
      `, [questionIds]);
      const reference = references.rows[0];
      if (reference.has_exams || reference.has_answers) {
        await client.query('ROLLBACK');
        return res.status(409).json({
          error: 'এই set-এর প্রশ্ন exam-এ ব্যবহৃত হয়েছে; তাই set মুছে ফেলা যাবে না',
        });
      }
      await client.query('DELETE FROM questions WHERE id = ANY($1::uuid[]);', [
        questionIds,
      ]);
      await client.query('COMMIT');
      return res.status(200).json({ deleted: true, count: questionIds.length });
    } catch (error: any) {
      await client.query('ROLLBACK');
      console.error('Error deleting question-bank set:', error);
      return res.status(500).json({ error: error.message });
    } finally {
      client.release();
    }
  }

  private static _decodeMcqSetId(setId: string): {
    topicId: string;
    questionSet: string | null;
    examType: string | null;
  } | null {
    try {
      const value = JSON.parse(Buffer.from(setId, 'base64url').toString('utf8'));
      if (!Array.isArray(value) || typeof value[0] !== 'string') return null;
      return {
        topicId: value[0],
        questionSet: typeof value[1] === 'string' ? value[1] : null,
        examType: typeof value[2] === 'string' ? value[2] : null,
      };
    } catch {
      return null;
    }
  }
}

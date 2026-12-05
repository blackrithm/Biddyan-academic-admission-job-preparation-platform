import { Request, Response } from 'express';
import { randomUUID } from 'crypto';
import { pool } from '../config/db';
import { LeaderboardService } from '../services/leaderboardService';
import { AuthenticatedRequest } from '../middleware/auth';

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export class ExamController {
  static async getAdminResults(req: Request, res: Response) {
    const examId = req.query.examId as string | undefined;
    try {
      const result = await pool.query(`
        WITH RECURSIVE topic_categories AS (
          SELECT topic.id AS topic_id,
                 topic.question_type,
                 COALESCE(root.name, topic.name) AS category_name
          FROM topics topic
          LEFT JOIN LATERAL (
            WITH RECURSIVE ancestors AS (
              SELECT id, name, parent_id
              FROM topics WHERE id = topic.id
              UNION ALL
              SELECT parent.id, parent.name, parent.parent_id
              FROM topics parent
              INNER JOIN ancestors child ON child.parent_id = parent.id
            )
            SELECT name FROM ancestors
            WHERE parent_id IS NULL
            LIMIT 1
          ) root ON TRUE
        ), exam_batch_metadata AS (
          SELECT relation.exam_id,
                 JSONB_AGG(DISTINCT JSONB_BUILD_OBJECT(
                   'id', batch.id::text,
                   'name', batch.name,
                   'examType', batch.exam_type
                 )) AS batches
          FROM exam_batch_exams relation
          INNER JOIN exam_batches batch ON batch.id = relation.batch_id
          GROUP BY relation.exam_id
        ), result_rows AS (
          SELECT attempt.id::text AS id,
                 attempt.exam_id::text AS exam_id,
                 attempt.user_id::text AS user_id,
                 attempt.score,
                 attempt.correct_count,
                 attempt.wrong_count,
                 attempt.rank,
                 attempt.submitted_at,
                 exam.title AS exam_title,
                 profile.display_name,
                 profile.phone_number,
                 category.category_name,
                 COALESCE(category.question_type, 'mcq') AS question_type,
                 COALESCE(batch.batches, '[]'::jsonb) AS batches,
                 NULL::int AS submitted_count,
                 NULL::text AS review_status,
                 TRUE AS editable
          FROM user_exam_attempts attempt
          INNER JOIN exams exam ON exam.id = attempt.exam_id
          LEFT JOIN users profile ON profile.id = attempt.user_id
          LEFT JOIN topic_categories category ON category.topic_id = exam.topic_id
          LEFT JOIN exam_batch_metadata batch ON batch.exam_id = exam.id

          UNION ALL

          SELECT CONCAT('written-batch:', submission.batch_id, ':', submission.exam_id, ':', submission.user_id) AS id,
                 submission.exam_id::text AS exam_id,
                 submission.user_id::text AS user_id,
                 CASE WHEN BOOL_AND(submission.marks_awarded IS NOT NULL)
                      THEN SUM(submission.marks_awarded) END AS score,
                 NULL::int AS correct_count,
                 NULL::int AS wrong_count,
                 NULL::int AS rank,
                 MAX(submission.submitted_at) AS submitted_at,
                 exam.title AS exam_title,
                 profile.display_name,
                 profile.phone_number,
                 category.category_name,
                 'written'::text AS question_type,
                 JSONB_BUILD_ARRAY(JSONB_BUILD_OBJECT(
                   'id', batch.id::text,
                   'name', batch.name,
                   'examType', batch.exam_type
                 )) AS batches,
                 COUNT(*)::int AS submitted_count,
                 CASE WHEN BOOL_AND(submission.marks_awarded IS NOT NULL)
                      THEN 'reviewed' ELSE 'pending' END AS review_status,
                 FALSE AS editable
          FROM written_exam_answer_submissions submission
          INNER JOIN exams exam ON exam.id = submission.exam_id
          INNER JOIN exam_batches batch ON batch.id = submission.batch_id
          INNER JOIN users profile ON profile.id = submission.user_id
          LEFT JOIN topic_categories category ON category.topic_id = exam.topic_id
          GROUP BY submission.batch_id, submission.exam_id, submission.user_id,
                   exam.title, profile.display_name, profile.phone_number,
                   category.category_name, batch.id, batch.name, batch.exam_type

          UNION ALL

          SELECT submission.id::text AS id,
                 NULL::text AS exam_id,
                 submission.user_id::text AS user_id,
                 NULL::numeric AS score,
                 NULL::int AS correct_count,
                 NULL::int AS wrong_count,
                 NULL::int AS rank,
                 submission.submitted_at,
                 CONCAT(category.category_name, ' / ', topic.name) AS exam_title,
                 profile.display_name,
                 profile.phone_number,
                 category.category_name,
                 'written'::text AS question_type,
                 '[]'::jsonb AS batches,
                 JSONB_ARRAY_LENGTH(submission.answers)::int AS submitted_count,
                 submission.review_status,
                 FALSE AS editable
          FROM written_exam_submissions submission
          INNER JOIN topics topic ON topic.id = submission.topic_id
          INNER JOIN topic_categories category ON category.topic_id = topic.id
          LEFT JOIN users profile ON profile.id = submission.user_id
        )
        SELECT * FROM result_rows
        WHERE ($1::text IS NULL OR exam_id = $1)
        ORDER BY submitted_at DESC;
      `, [examId ?? null]);
      return res.status(200).json(result.rows);
    } catch (error: any) {
      return res.status(500).json({ error: error.message });
    }
  }

  static async updateAdminResult(req: Request, res: Response) {
    const { attemptId } = req.params;
    const { score, correctCount, wrongCount } = req.body;
    const parsedScore = Number(score);
    const parsedCorrectCount = Number(correctCount);
    const parsedWrongCount = Number(wrongCount);
    if (score == null || correctCount == null || wrongCount == null ||
        !Number.isFinite(parsedScore) || parsedScore < 0 || parsedScore > 9999.99 ||
        !Number.isInteger(parsedCorrectCount) || parsedCorrectCount < 0 ||
        !Number.isInteger(parsedWrongCount) || parsedWrongCount < 0) {
      return res.status(400).json({ error: 'Provide a valid non-negative score and answer counts' });
    }

    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const result = await client.query(`
        UPDATE user_exam_attempts
        SET score = $1, correct_count = $2, wrong_count = $3
        WHERE id = $4
        RETURNING exam_id;
      `, [parsedScore, parsedCorrectCount, parsedWrongCount, attemptId]);
      if (result.rows.length === 0) {
        await client.query('ROLLBACK');
        return res.status(404).json({ error: 'Result not found' });
      }

      const examId = result.rows[0].exam_id;
      await client.query(`
        WITH ranked_attempts AS (
          SELECT id, RANK() OVER (ORDER BY score DESC, submitted_at ASC)::int AS rank
          FROM user_exam_attempts
          WHERE exam_id = $1
        )
        UPDATE user_exam_attempts AS attempt
        SET rank = ranked_attempts.rank
        FROM ranked_attempts
        WHERE attempt.id = ranked_attempts.id;
      `, [examId]);
      const updated = await client.query(
        'SELECT * FROM user_exam_attempts WHERE id = $1;',
        [attemptId],
      );
      await client.query('COMMIT');
      return res.status(200).json(updated.rows[0]);
    } catch (error: any) {
      await client.query('ROLLBACK');
      return res.status(500).json({ error: error.message });
    } finally {
      client.release();
    }
  }
  /**
   * DYNAMIC EXAM GENERATION API
   * Fetches random questions across hierarchical categories (Topic + Children Sub-topics)
   */
  static async generateDynamicExam(req: Request, res: Response) {
    const {
      topicId,
      questionCount = 10,
      durationMinutes,
      title = 'Instant Practice Exam',
      topicQuestions,
      perQuestionMark = 1,
      passMark,
      negativeMarking = 0.25,
    } = req.body;

    const selections = Array.isArray(topicQuestions) && topicQuestions.length > 0
      ? topicQuestions
      : topicId
        ? [{ topicId, questionCount }]
        : [];
    if (selections.length === 0) {
      return res.status(400).json({ error: 'At least one topic and question count are required' });
    }
    const resolvedPerQuestionMark = Number(perQuestionMark);
    if (!Number.isFinite(resolvedPerQuestionMark) || resolvedPerQuestionMark < 0.01 || resolvedPerQuestionMark > 100) {
      return res.status(400).json({ error: 'perQuestionMark must be between 0.01 and 100' });
    }

    try {
      const creatorId = (req as AuthenticatedRequest).auth?.userId ?? null;
      const selectedQuestions = new Map<string, any>();
      for (const selection of selections) {
        const selectedTopicId = String(selection.topicId || '');
        const selectedCount = Math.max(1, Math.min(200, Number(selection.questionCount) || 0));
        if (!selectedTopicId || selectedCount <= 0) continue;
        const topicTreeResult = await pool.query(`
          WITH RECURSIVE subtopics AS (
            SELECT id FROM topics WHERE id = $1::uuid
            UNION ALL
            SELECT t.id FROM topics t
            INNER JOIN subtopics s ON t.parent_id = s.id
          )
          SELECT id FROM subtopics;
        `, [selectedTopicId]);
        const topicIds = topicTreeResult.rows.map(row => row.id);
        if (topicIds.length === 0) continue;
        const questionsResult = await pool.query(`
          SELECT id, topic_id, question_text, option_a, option_b, option_c, option_d,
                 previous_years, difficulty_level
          FROM questions
          WHERE topic_id = ANY($1::uuid[])
          ORDER BY RANDOM()
          LIMIT $2;
        `, [topicIds, selectedCount]);
        for (const question of questionsResult.rows) selectedQuestions.set(question.id, question);
      }

      const questions = [...selectedQuestions.values()];
      if (questions.length === 0) {
        return res.status(404).json({ error: 'No questions found for the selected topic tree' });
      }

      const totalMarks = Number((questions.length * resolvedPerQuestionMark).toFixed(2));
      if (totalMarks > 9999.99) {
        return res.status(400).json({ error: 'Exam total marks cannot exceed 9999.99' });
      }
      const resolvedPassMark = passMark == null ? totalMarks * 0.4 : Number(passMark);
      const newExamQuery = `
        INSERT INTO exams (title, topic_id, total_marks, pass_mark, negative_marking_per_wrong, duration_minutes, is_live)
        VALUES ($1, $2, $3, $4, $5, $6, $7)
        RETURNING *;
      `;
      const examResult = await pool.query(newExamQuery, [
        title,
        selections[0]?.topicId || null,
        totalMarks,
        resolvedPassMark,
        Number(negativeMarking),
        Number(durationMinutes) || totalMarks,
        false,
      ]);

      if (creatorId) {
        await pool.query('UPDATE exams SET created_by = $2 WHERE id = $1', [examResult.rows[0].id, creatorId]);
      }

      const exam = examResult.rows[0];

      // 4. Map questions to exam
      const junctionValues = questions.map((_, i) => `($1, $${i + 2})`).join(', ');
      const junctionQuery = `
        INSERT INTO exam_questions (exam_id, question_id)
        VALUES ${junctionValues};
      `;
      await pool.query(junctionQuery, [exam.id, ...questions.map(q => q.id)]);

      return res.status(201).json({
        exam,
        questions,
      });
    } catch (error: any) {
      console.error('Error generating dynamic exam:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  /**
   * LIST ALL EXAMS
   */
  static async getExams(req: Request, res: Response) {
    try {
      const query = `
        SELECT e.*, t.name as topic_name, t.question_type,
               COUNT(eq.question_id)::int as question_count
        FROM exams e
        LEFT JOIN topics t ON e.topic_id = t.id
        LEFT JOIN exam_questions eq ON eq.exam_id = e.id
        GROUP BY e.id, t.name, t.question_type
        ORDER BY e.created_at DESC;
      `;
      const result = await pool.query(query);
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing exams:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async getAdminExams(_req: Request, res: Response) {
    try {
      const result = await pool.query(`
        SELECT e.*, topic.name AS topic_name,
               topic.question_type,
               (SELECT COUNT(*)::int
                FROM exam_questions question_link
                WHERE question_link.exam_id = e.id) AS mcq_question_count,
               COALESCE(written.question_count, 0)::int AS written_question_count
        FROM exams e
        LEFT JOIN topics topic ON topic.id = e.topic_id
        LEFT JOIN LATERAL (
          WITH RECURSIVE topic_tree AS (
            SELECT e.topic_id AS id WHERE e.topic_id IS NOT NULL
            UNION ALL
            SELECT child.id
            FROM topics child
            JOIN topic_tree parent ON child.parent_id = parent.id
          )
          SELECT COUNT(*) AS question_count
          FROM written_questions question
          JOIN topic_tree ON topic_tree.id = question.topic_id
        ) written ON TRUE
        ORDER BY e.created_at DESC;
      `);
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing admin exams:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async updateAdminExam(req: Request, res: Response) {
    const examId = req.params.id;
    const { title, totalMarks, passMark, negativeMarking, duration, isLive, startsAt, endsAt } = req.body;
    const parsedTotalMarks = Number(totalMarks);
    const parsedPassMark = Number(passMark);
    const parsedNegativeMarking = Number(negativeMarking);
    const parsedDuration = Number(duration);
    const parsedStart = startsAt ? new Date(startsAt) : null;
    const parsedEnd = endsAt ? new Date(endsAt) : null;
    if (typeof title !== 'string' || !title.trim() ||
        !Number.isFinite(parsedTotalMarks) || parsedTotalMarks <= 0 ||
        !Number.isFinite(parsedPassMark) || parsedPassMark < 0 || parsedPassMark > parsedTotalMarks ||
        !Number.isFinite(parsedNegativeMarking) || parsedNegativeMarking < 0 ||
        !Number.isInteger(parsedDuration) || parsedDuration <= 0 ||
        (parsedStart && Number.isNaN(parsedStart.getTime())) ||
        (parsedEnd && Number.isNaN(parsedEnd.getTime())) ||
        (parsedStart && parsedEnd && parsedEnd <= parsedStart)) {
      return res.status(400).json({ error: 'পরীক্ষার তথ্যগুলো সঠিকভাবে পূরণ করুন' });
    }

    try {
      const result = await pool.query(`
        UPDATE exams
        SET title = $1, total_marks = $2, pass_mark = $3,
            negative_marking_per_wrong = $4, duration_minutes = $5,
            is_live = $6, starts_at = $7, ends_at = $8
        WHERE id = $9
        RETURNING *;
      `, [
        title.trim(), parsedTotalMarks, parsedPassMark, parsedNegativeMarking,
        parsedDuration, Boolean(isLive), parsedStart, parsedEnd, examId,
      ]);
      if (result.rows.length === 0) return res.status(404).json({ error: 'Exam not found' });
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error updating admin exam:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async deleteAdminExam(req: Request, res: Response) {
    const examId = req.params.id;
    try {
      const related = await pool.query(`
        SELECT EXISTS (SELECT 1 FROM user_exam_attempts WHERE exam_id = $1) AS has_attempts,
               EXISTS (SELECT 1 FROM exam_batch_exams WHERE exam_id = $1) AS has_batch_schedule,
               EXISTS (
                 SELECT 1 FROM written_exam_answer_submissions WHERE exam_id = $1
               ) AS has_written_submissions;
      `, [examId]);
      if (related.rows.length === 0) return res.status(404).json({ error: 'Exam not found' });
      const record = related.rows[0];
      if (record.has_attempts || record.has_batch_schedule || record.has_written_submissions) {
        return res.status(409).json({
          error: 'এই পরীক্ষায় attempt, written submission বা batch schedule আছে; আগে সেগুলো সরান',
        });
      }
      const result = await pool.query('DELETE FROM exams WHERE id = $1 RETURNING id;', [examId]);
      if (result.rows.length === 0) return res.status(404).json({ error: 'Exam not found' });
      return res.status(200).json({ deleted: true, id: result.rows[0].id });
    } catch (error: any) {
      console.error('Error deleting admin exam:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async getMyExams(req: Request, res: Response) {
    try {
      const userId = (req as AuthenticatedRequest).auth!.userId;
      const result = await pool.query(`
        SELECT e.*, t.name AS topic_name,
               COUNT(eq.question_id)::int AS question_count
        FROM exams e
        LEFT JOIN topics t ON e.topic_id = t.id
        LEFT JOIN exam_questions eq ON eq.exam_id = e.id
        WHERE e.created_by = $1
        GROUP BY e.id, t.name
        ORDER BY e.created_at DESC;
      `, [userId]);
      return res.status(200).json(result.rows);
    } catch (error: any) {
      return res.status(500).json({ error: error.message });
    }
  }

  /**
   * AUTOMATIC ANSWER EVALUATION & SUBMISSION
   * Calculates scores, applies negative marks, saves DB record, updates live leaderboards.
   */
  static async submitExam(req: Request, res: Response) {
    const { examId: requestedExamId } = req.params;
    const { userId, answers } = req.body; // answers structure: Array<{ questionId: string, selectedOption: 'A' | 'B' | 'C' | 'D' }>

    const authenticatedUserId = (req as AuthenticatedRequest).auth?.userId;
    if ((!userId && !authenticatedUserId) || !Array.isArray(answers)) {
      return res.status(400).json({ error: 'userId and an array of answers are required' });
    }

    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      let examId = requestedExamId;
      if (requestedExamId === 'mock-exam-id') {
        const fallback = await client.query(
          'SELECT id FROM exams ORDER BY created_at DESC LIMIT 1;'
        );
        if (fallback.rows.length === 0) {
          throw new Error('Exam target not found');
        }
        examId = fallback.rows[0].id;
      }

      // 1. Fetch Exam rules
      const examQuery = 'SELECT * FROM exams WHERE id = $1;';
      const examRes = await client.query(examQuery, [examId]);
      if (examRes.rows.length === 0) {
        throw new Error('Exam target not found');
      }
      const exam = examRes.rows[0];

      const batchAccess = await client.query(`
        SELECT EXISTS (
          SELECT 1 FROM exam_batch_exams be
          JOIN exam_batch_enrollments en ON en.batch_id = be.batch_id
          WHERE be.exam_id = $1 AND en.user_id = $2
        ) AS has_access,
        EXISTS (
          SELECT 1 FROM exam_batch_exams be WHERE be.exam_id = $1
        ) AS is_batch_exam,
        EXISTS (
          SELECT 1 FROM exam_batch_exams be
          JOIN exam_batches b ON b.id = be.batch_id
          WHERE be.exam_id = $1 AND b.demo_exam_ids @> ARRAY[$1::uuid]
        ) AS is_demo
      `, [examId, (req as AuthenticatedRequest).auth?.userId ?? null]);
      const batchStatus = batchAccess.rows[0];
      if (batchStatus.is_batch_exam && !batchStatus.has_access && !batchStatus.is_demo) {
        await client.query('ROLLBACK');
        return res.status(403).json({ error: 'Batch exam শুধু enrolled শিক্ষার্থীরা নির্ধারিত সময়ে দিতে পারবেন' });
      }
      const requestedUserId =
        typeof userId === 'string' && UUID_PATTERN.test(userId)
          ? userId
          : randomUUID();
      const effectiveUserId = authenticatedUserId ?? requestedUserId;

      // 2. Fetch correct options of questions
      const questionIds = answers.map(a => a.questionId);
      const correctAnswersQuery = `
        SELECT q.id, q.correct_option, q.explanation
        FROM questions q
        JOIN exam_questions eq ON eq.question_id = q.id
        WHERE eq.exam_id = $1 AND q.id = ANY($2::uuid[]);
      `;
      const correctAnswersRes = await client.query(correctAnswersQuery, [examId, questionIds]);
      const examQuestionCountRes = await client.query(
        'SELECT COUNT(*)::int AS question_count FROM exam_questions WHERE exam_id = $1;',
        [examId],
      );
      const examQuestionCount = Number(examQuestionCountRes.rows[0]?.question_count ?? 0);
      if (examQuestionCount === 0) throw new Error('Exam has no questions');
      const answerKey = new Map<string, { correct_option: string, explanation: string }>();
      correctAnswersRes.rows.forEach(row => {
        answerKey.set(row.id, { correct_option: row.correct_option, explanation: row.explanation });
      });

      // 3. Compute marking evaluation
      let correctCount = 0;
      let wrongCount = 0;
      const questionWeight = Number(exam.total_marks) / examQuestionCount;
      const negMarkFactor = Number(exam.negative_marking_per_wrong);

      const resolvedAnswers: Array<{ questionId: string, selectedOption: string, isCorrect: boolean, correctOption: string, explanation: string }> = [];

      for (const item of answers) {
        const key = answerKey.get(item.questionId);
        if (!key) continue;

        const isCorrect = key.correct_option === item.selectedOption;
        if (isCorrect) {
          correctCount++;
        } else {
          wrongCount++;
        }

        resolvedAnswers.push({
          questionId: item.questionId,
          selectedOption: item.selectedOption,
          isCorrect,
          correctOption: key.correct_option,
          explanation: key.explanation || ''
        });
      }

      const totalDeduction = wrongCount * negMarkFactor * questionWeight;
      const rawScore = (correctCount * questionWeight) - totalDeduction;
      const finalScore = Math.max(0, parseFloat(rawScore.toFixed(2))); // Prevent scores from dropping below 0

      // 4. Save User Attempt Header
      const attemptQuery = `
        INSERT INTO user_exam_attempts (user_id, exam_id, score, correct_count, wrong_count)
        VALUES ($1, $2, $3, $4, $5)
        RETURNING *;
      `;
      const attemptRes = await client.query(attemptQuery, [effectiveUserId, examId, finalScore, correctCount, wrongCount]);
      const attemptId = attemptRes.rows[0].id;

      // 5. Bulk Insert Individual Answers
      const answerInsertValues: string[] = [];
      const queryParams: any[] = [];
      resolvedAnswers.forEach((ans, idx) => {
        const offset = idx * 4;
        answerInsertValues.push(`($${offset + 1}, $${offset + 2}, $${offset + 3}, $${offset + 4})`);
        queryParams.push(attemptId, ans.questionId, ans.selectedOption, ans.isCorrect);
      });

      const bulkAnswersQuery = `
        INSERT INTO user_answers (attempt_id, question_id, selected_option, is_correct)
        VALUES ${answerInsertValues.join(', ')};
      `;
      if (resolvedAnswers.length > 0) {
        await client.query(bulkAnswersQuery, queryParams);
      }

      const resultSummary = await client.query(`
        WITH ranked_attempts AS (
          SELECT id, RANK() OVER (ORDER BY score DESC, submitted_at ASC)::int AS rank
          FROM user_exam_attempts
          WHERE exam_id = $1
        ), updated_attempts AS (
          UPDATE user_exam_attempts AS attempt
          SET rank = ranked_attempts.rank
          FROM ranked_attempts
          WHERE attempt.id = ranked_attempts.id
          RETURNING attempt.id, attempt.rank
        ), summary AS (
          SELECT COUNT(*)::int AS total_examinees,
                 COUNT(*) FILTER (WHERE score >= $3)::int AS pass_count
          FROM user_exam_attempts
          WHERE exam_id = $1
        )
        SELECT updated_attempts.rank, summary.total_examinees, summary.pass_count
        FROM updated_attempts
        CROSS JOIN summary
        WHERE updated_attempts.id = $2;
      `, [examId, attemptId, Number(exam.pass_mark)]);
      const resultStats = resultSummary.rows[0];

      await client.query('COMMIT');

      // Keep Redis failures from blocking a result whose database transaction succeeded.
      void (async () => {
        await LeaderboardService.submitScore(examId, effectiveUserId, finalScore);
        await Promise.all([
          LeaderboardService.getUserRankAndScore(examId, effectiveUserId),
          LeaderboardService.getParticipantCount(examId),
        ]);
      })().catch(error => {
        console.error('Leaderboard synchronization failed after exam submission:', error);
      });

      return res.status(200).json({
        attemptId,
        score: finalScore,
        correctCount,
        wrongCount,
        rank: resultStats?.rank ?? null,
        totalExaminees: resultStats?.total_examinees ?? 0,
        passCount: resultStats?.pass_count ?? 0,
        breakdown: resolvedAnswers
      });
    } catch (error: any) {
      await client.query('ROLLBACK');
      console.error('Submission transaction failed:', error);
      return res.status(500).json({ error: error.message });
    } finally {
      client.release();
    }
  }

  /**
   * GET LIVE LEADERBOARD
   */
  static async getExamLeaderboard(req: Request, res: Response) {
    const { examId } = req.params;
    const limit = parseInt(req.query.limit as string || '100');

    try {
      const leaderboard = await LeaderboardService.getLeaderboard(examId, limit);
      const totalExaminees = await LeaderboardService.getParticipantCount(examId);

      return res.status(200).json({
        totalExaminees,
        leaderboard
      });
    } catch (error: any) {
      console.error('Error fetching leaderboard:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async getExamParticipants(req: Request, res: Response) {
    try {
      const userId = (req as AuthenticatedRequest).auth!.userId;
      const result = await pool.query(`
        SELECT a.id AS attempt_id, a.user_id, COALESCE(u.display_name, 'শিক্ষার্থী') AS display_name,
               a.score, a.correct_count, a.wrong_count, a.submitted_at,
               RANK() OVER (ORDER BY a.score DESC, a.submitted_at ASC)::int AS rank
        FROM user_exam_attempts a
        LEFT JOIN users u ON u.id = a.user_id
        JOIN exams e ON e.id = a.exam_id
        WHERE a.exam_id = $1 AND e.created_by = $2
        ORDER BY rank ASC, a.submitted_at ASC`,
        [req.params.examId, userId],
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      return res.status(500).json({ error: error.message });
    }
  }

  /**
   * CREATE OR SCHEDULE EXAM (Admin API)
   */
  static async createExam(req: Request, res: Response) {
    const {
      title,
      topicId,
      totalMarks,
      passMark,
      negativeMarking,
      duration,
      isLive,
      startsAt,
      endsAt,
      questionIds,
    } = req.body;
    const parsedTotalMarks = Number(totalMarks);
    const parsedPassMark = passMark == null ? 0 : Number(passMark);
    const parsedDuration = Number(duration);
    const parsedNegativeMarking =
      negativeMarking == null ? 0.25 : Number(negativeMarking);

    if (typeof title !== 'string' || !title.trim() ||
        !Number.isFinite(parsedTotalMarks) || parsedTotalMarks <= 0 ||
        parsedTotalMarks > 9999.99 || !Number.isFinite(parsedDuration) ||
        !Number.isInteger(parsedDuration) || parsedDuration <= 0) {
      return res.status(400).json({ error: 'title, totalMarks, and duration are required' });
    }
    if (!Number.isFinite(parsedPassMark) || parsedPassMark < 0 ||
        parsedPassMark > parsedTotalMarks) {
      return res.status(400).json({ error: 'passMark must be between 0 and totalMarks' });
    }
    if (!Number.isFinite(parsedNegativeMarking) || parsedNegativeMarking < 0) {
      return res.status(400).json({ error: 'negativeMarking must be a non-negative number' });
    }

    const parsedStart = startsAt ? new Date(startsAt) : null;
    const parsedEnd = endsAt ? new Date(endsAt) : null;
    if ((parsedStart && Number.isNaN(parsedStart.getTime())) ||
        (parsedEnd && Number.isNaN(parsedEnd.getTime()))) {
      return res.status(400).json({ error: 'startsAt and endsAt must be valid dates' });
    }

    const scheduledStart = parsedStart?.toISOString() ??
      (isLive ? new Date().toISOString() : null);
    const scheduledEnd = parsedEnd?.toISOString() ??
      (isLive && scheduledStart
        ? new Date(new Date(scheduledStart).getTime() + parsedDuration * 60000).toISOString()
        : null);
    if (scheduledStart && scheduledEnd &&
        new Date(scheduledEnd).getTime() <= new Date(scheduledStart).getTime()) {
      return res.status(400).json({ error: 'endsAt must be later than startsAt' });
    }

    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const insertQuery = `
        INSERT INTO exams (title, topic_id, total_marks, pass_mark, negative_marking_per_wrong, duration_minutes, is_live, starts_at, ends_at, created_by)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
        RETURNING *;
      `;
      const resExam = await client.query(insertQuery, [
        title.trim(),
        topicId || null,
        parsedTotalMarks,
        parsedPassMark,
        parsedNegativeMarking,
        parsedDuration,
        isLive || false,
        scheduledStart,
        scheduledEnd,
        (req as AuthenticatedRequest).auth?.userId ?? null,
      ]);
      const exam = resExam.rows[0];

      if (questionIds && Array.isArray(questionIds) && questionIds.length > 0) {
        const valuesString = questionIds.map((_, i) => `($1, $${i + 2})`).join(', ');
        const junctionQuery = `
          INSERT INTO exam_questions (exam_id, question_id)
          VALUES ${valuesString};
        `;
        await client.query(junctionQuery, [exam.id, ...questionIds]);
      }

      await client.query('COMMIT');
      return res.status(201).json(exam);
    } catch (error: any) {
      await client.query('ROLLBACK');
      console.error('Error creating exam:', error);
      return res.status(500).json({ error: error.message });
    } finally {
      client.release();
    }
  }

  /**
   * FETCH SPECIFIC EXAM WITH QUESTIONS
   */
  static async getExamById(req: Request, res: Response) {
    const { id } = req.params;
    try {
      let examId = id;
      if (id === 'mock-exam-id') {
        const fallback = await pool.query(
          'SELECT id FROM exams ORDER BY created_at DESC LIMIT 1;'
        );
        if (fallback.rows.length === 0) {
          return res.status(404).json({ error: 'Exam not found' });
        }
        examId = fallback.rows[0].id;
      }

      const examQuery = `SELECT * FROM exams WHERE id = $1;`;
      const examRes = await pool.query(examQuery, [examId]);
      if (examRes.rows.length === 0) {
        return res.status(404).json({ error: 'Exam not found' });
      }

      const batchAccess = await pool.query(`
        SELECT EXISTS (
          SELECT 1 FROM exam_batch_exams be
          JOIN exam_batch_enrollments en ON en.batch_id = be.batch_id
          WHERE be.exam_id = $1 AND en.user_id = $2
        ) AS has_access,
        EXISTS (
          SELECT 1 FROM exam_batch_exams be WHERE be.exam_id = $1
        ) AS is_batch_exam,
        EXISTS (
          SELECT 1 FROM exam_batch_exams be
          JOIN exam_batches b ON b.id = be.batch_id
          WHERE be.exam_id = $1 AND b.demo_exam_ids @> ARRAY[$1::uuid]
        ) AS is_demo
      `, [examId, (req as AuthenticatedRequest).auth?.userId ?? null]);
      const batchStatus = batchAccess.rows[0];
      if (batchStatus.is_batch_exam && !batchStatus.has_access && !batchStatus.is_demo) {
        return res.status(403).json({ error: 'Batch exam শুধু enrolled শিক্ষার্থীরা নির্ধারিত সময়ে খুলতে পারবেন' });
      }

      const questionsQuery = `
         SELECT q.id, q.topic_id, q.question_text, q.option_a, q.option_b, q.option_c, q.option_d,
           NULL::text AS correct_option, NULL::text AS explanation,
           q.previous_years, q.difficulty_level,
           q.exam_type, q.question_set, q.source
        FROM exam_questions eq
        JOIN questions q ON eq.question_id = q.id
        WHERE eq.exam_id = $1;
      `;
      const questionsRes = await pool.query(questionsQuery, [examId]);

      return res.status(200).json({
        ...examRes.rows[0],
        questions: questionsRes.rows
      });
    } catch (error: any) {
      console.error('Error getting exam by id:', error);
      return res.status(500).json({ error: error.message });
    }
  }
}

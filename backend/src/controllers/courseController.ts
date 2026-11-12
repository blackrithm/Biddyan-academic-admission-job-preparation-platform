import { Request, Response } from 'express';
import fs from 'fs';
import multer from 'multer';
import path from 'path';
import { pool } from '../config/db';
import { AuthenticatedRequest } from '../middleware/auth';

const paymentProviders = ['bkash', 'nagad', 'rocket'];
const paymentReceiver = '01301051585';
const uploadDirectory = path.resolve(process.cwd(), 'uploads');
fs.mkdirSync(uploadDirectory, { recursive: true });

export const courseCoverUpload = multer({
  storage: multer.diskStorage({
    destination: uploadDirectory,
    filename: (_req, file, callback) => {
      const extension = path.extname(file.originalname).toLowerCase();
      callback(null, `${Date.now()}-${Math.random().toString(36).slice(2)}${extension}`);
    },
  }),
  limits: { fileSize: 8 * 1024 * 1024, files: 1 },
  fileFilter: (_req, file, callback) => {
    const extension = path.extname(file.originalname).toLowerCase();
    const validImage = file.mimetype.startsWith('image/') &&
      ['.jpg', '.jpeg', '.png'].includes(extension);
    if (!validImage) {
      callback(new Error('কভার ইমেজ JPG, JPEG অথবা PNG হতে হবে'));
      return;
    }
    callback(null, true);
  },
});

const getUserId = (req: Request) =>
  (req as AuthenticatedRequest).auth?.userId ?? null;

function youtubeUrl(value: unknown) {
  try {
    const url = new URL(String(value ?? ''));
    const host = url.hostname.toLowerCase().replace(/^www\./, '');
    return url.protocol === 'https:' && (host === 'youtu.be'
      ? url.pathname.length > 1
      : (host === 'youtube.com' || host.endsWith('.youtube.com')) &&
          (Boolean(url.searchParams.get('v')) ||
            /^\/(embed|shorts|live)\/[^/]+/.test(url.pathname)));
  } catch {
    return false;
  }
}

function validateCourse(body: any) {
  if (!String(body.title ?? '').trim()) return 'Course title is required';
  if (!Number.isFinite(Number(body.price ?? 0)) || Number(body.price ?? 0) < 0) {
    return 'Price must be non-negative';
  }
  const modules = Array.isArray(body.modules) ? body.modules : [];
  if (body.isPublished && modules.length === 0) return 'Add at least one module before publishing';
  if (body.isPublished && !modules.some((module: any) => Array.isArray(module.lessons) && module.lessons.length > 0)) {
    return 'Add at least one video lesson before publishing';
  }
  for (const module of modules) {
    if (!String(module.title ?? '').trim()) return 'Every module needs a title';
    for (const question of Array.isArray(module.questions) ? module.questions : []) {
      if (!String(question.prompt ?? '').trim() ||
          !Array.isArray(question.options) || question.options.length < 2 ||
          !Number.isInteger(Number(question.correctIndex)) ||
          Number(question.correctIndex) < 0 ||
          Number(question.correctIndex) >= question.options.length) {
        return 'Each exam question needs a prompt, at least two options, and a valid answer';
      }
    }
    for (const lesson of Array.isArray(module.lessons) ? module.lessons : []) {
      if (!String(lesson.title ?? '').trim()) return 'Every lesson needs a title';
      if (!youtubeUrl(lesson.videoUrl)) return 'Every lesson needs a valid YouTube URL';
      if (!Number.isInteger(Number(lesson.durationMinutes ?? 0)) ||
          Number(lesson.durationMinutes ?? 0) < 0) {
        return 'Lesson duration must be non-negative';
      }
      for (const resource of Array.isArray(lesson.resources) ? lesson.resources : []) {
        try {
          if (!['http:', 'https:'].includes(new URL(String(resource.url ?? '')).protocol)) {
            return 'Resource URLs must use HTTP or HTTPS';
          }
        } catch {
          return 'Each resource needs a valid URL';
        }
      }
    }
  }
  return null;
}

async function details(courseId: string, userId: string | null, includeDraft = false) {
  const found = await pool.query(`
    SELECT c.*,
      EXISTS (SELECT 1 FROM course_enrollments e WHERE e.course_id = c.id AND e.user_id = $2) AS enrolled,
      (SELECT COUNT(*)::int FROM course_enrollments e WHERE e.course_id = c.id) AS enrolled_count
    FROM courses c WHERE c.id = $1 AND ($3::boolean OR c.is_published)
  `, [courseId, userId, includeDraft]);
  if (!found.rows.length) return null;
  const course = found.rows[0];
  const unlocked = Boolean(course.enrolled);
  const paymentResult = userId ? await pool.query(`
    SELECT status,review_note,created_at FROM course_payment_requests
    WHERE course_id=$1 AND user_id=$2 ORDER BY created_at DESC LIMIT 1
  `, [courseId, userId]) : { rows: [] };
  const progressRows = unlocked && userId ? await pool.query(`
    SELECT p.lesson_id FROM course_lesson_progress p
    JOIN course_lessons l ON l.id = p.lesson_id
    JOIN course_modules m ON m.id = l.module_id
    WHERE m.course_id = $1 AND p.user_id = $2
  `, [courseId, userId]) : { rows: [] };
  const complete = new Set(progressRows.rows.map((row: any) => row.lesson_id));
  const moduleRows = await pool.query(
    'SELECT * FROM course_modules WHERE course_id = $1 ORDER BY sort_order, created_at',
    [courseId],
  );
  let totalLessons = 0;
  let completedLessons = 0;
  const modules = [];
  for (const module of moduleRows.rows) {
    const lessonsFound = await pool.query(
      'SELECT * FROM course_lessons WHERE module_id = $1 ORDER BY sort_order, created_at',
      [module.id],
    );
    const lessons = lessonsFound.rows.map((lesson: any) => {
      totalLessons++;
      const completed = complete.has(lesson.id);
      if (completed) completedLessons++;
      return {
        id: lesson.id,
        title: lesson.title,
        topic: lesson.topic,
        durationMinutes: lesson.duration_minutes,
        videoUrl: unlocked ? lesson.video_url : null,
        notes: unlocked ? lesson.notes : null,
        resources: unlocked ? lesson.resources_json : [],
        completed,
      };
    });
    const questions = Array.isArray(module.quiz_json) ? module.quiz_json : [];
    modules.push({
      id: module.id,
      title: module.title,
      description: module.description,
      quizTitle: module.quiz_title,
      quizPassMark: module.quiz_pass_mark,
      questions: unlocked ? questions.map(({ prompt, options, explanation }: any) => ({ prompt, options, explanation })) : [],
      lessonCount: lessons.length,
      lessons,
    });
  }
  return {
    id: course.id,
    title: course.title,
    subtitle: course.subtitle,
    description: course.description,
    category: course.category,
    level: course.level,
    thumbnailUrl: course.thumbnail_url,
    price: Number(course.price),
    isPublished: course.is_published,
    enrolled: unlocked,
    enrolledCount: Number(course.enrolled_count),
    paymentRequest: paymentResult.rows[0] ?? null,
    lessonCount: totalLessons,
    completedLessons,
    progress: totalLessons ? Math.round(completedLessons * 100 / totalLessons) : 0,
    modules,
  };
}

async function saveTree(client: any, courseId: string, modules: any[]) {
  const keptModules: string[] = [];
  for (const [moduleIndex, module] of modules.entries()) {
    const values = [
      String(module.title).trim(), String(module.description ?? '').trim(), moduleIndex,
      String(module.quizTitle ?? 'Module exam').trim(),
      Math.max(0, Math.min(100, Number(module.quizPassMark ?? 60))),
      JSON.stringify(Array.isArray(module.questions) ? module.questions : []),
      JSON.stringify(Array.isArray(module.topicPath) ? module.topicPath : []),
    ];
    let moduleId = String(module.id ?? '');
    if (moduleId) {
      const updated = await client.query(`
        UPDATE course_modules SET title=$1, description=$2, sort_order=$3,
          quiz_title=$4, quiz_pass_mark=$5, quiz_json=$6::jsonb,
          topic_path_json=$7::jsonb
        WHERE id=$8 AND course_id=$9 RETURNING id
      `, [...values, moduleId, courseId]);
      if (!updated.rows.length) throw new Error('Module does not belong to this course');
    } else {
      const inserted = await client.query(`
        INSERT INTO course_modules (course_id,title,description,sort_order,quiz_title,quiz_pass_mark,quiz_json,topic_path_json)
        VALUES ($1,$2,$3,$4,$5,$6,$7::jsonb,$8::jsonb) RETURNING id
      `, [courseId, ...values]);
      moduleId = inserted.rows[0].id;
    }
    keptModules.push(moduleId);
    const keptLessons: string[] = [];
    const lessons = Array.isArray(module.lessons) ? module.lessons : [];
    for (const [lessonIndex, lesson] of lessons.entries()) {
      const lessonValues = [
        String(lesson.title).trim(), String(lesson.topic ?? '').trim(),
        String(lesson.videoUrl).trim(), Number(lesson.durationMinutes ?? 0),
        String(lesson.notes ?? '').trim(),
        JSON.stringify(Array.isArray(lesson.resources) ? lesson.resources : []), lessonIndex,
      ];
      let lessonId = String(lesson.id ?? '');
      if (lessonId) {
        const updated = await client.query(`
          UPDATE course_lessons SET title=$1, topic=$2, video_url=$3, duration_minutes=$4,
            notes=$5, resources_json=$6::jsonb, sort_order=$7
          WHERE id=$8 AND module_id=$9 RETURNING id
        `, [...lessonValues, lessonId, moduleId]);
        if (!updated.rows.length) throw new Error('Lesson does not belong to this module');
      } else {
        const inserted = await client.query(`
          INSERT INTO course_lessons (module_id,title,topic,video_url,duration_minutes,notes,resources_json,sort_order)
          VALUES ($1,$2,$3,$4,$5,$6,$7::jsonb,$8) RETURNING id
        `, [moduleId, ...lessonValues]);
        lessonId = inserted.rows[0].id;
      }
      keptLessons.push(lessonId);
    }
    await client.query(
      'DELETE FROM course_lessons WHERE module_id=$1 AND NOT (id=ANY($2::uuid[]))',
      [moduleId, keptLessons],
    );
  }
  await client.query(
    'DELETE FROM course_modules WHERE course_id=$1 AND NOT (id=ANY($2::uuid[]))',
    [courseId, keptModules],
  );
}

export class CourseController {
  static async list(req: Request, res: Response) {
    try {
      const result = await pool.query(`
        SELECT c.id,c.title,c.subtitle,c.description,c.category,c.level,c.thumbnail_url,c.price,
          EXISTS (SELECT 1 FROM course_enrollments e WHERE e.course_id=c.id AND e.user_id=$1) AS is_enrolled,
          (SELECT COUNT(*)::int FROM course_enrollments e WHERE e.course_id=c.id) AS enrolled_count,
          (SELECT COUNT(*)::int FROM course_modules m WHERE m.course_id=c.id) AS module_count,
          (SELECT COUNT(*)::int FROM course_lessons l JOIN course_modules m ON m.id=l.module_id WHERE m.course_id=c.id) AS lesson_count,
          (SELECT COUNT(*)::int FROM course_lesson_progress p JOIN course_lessons l ON l.id=p.lesson_id JOIN course_modules m ON m.id=l.module_id WHERE m.course_id=c.id AND p.user_id=$1) AS completed_lessons,
          CASE WHEN (SELECT COUNT(*) FROM course_lessons l JOIN course_modules m ON m.id=l.module_id WHERE m.course_id=c.id)=0 THEN 0
            ELSE ROUND(100.0 * (SELECT COUNT(*) FROM course_lesson_progress p JOIN course_lessons l ON l.id=p.lesson_id JOIN course_modules m ON m.id=l.module_id WHERE m.course_id=c.id AND p.user_id=$1) /
              (SELECT COUNT(*) FROM course_lessons l JOIN course_modules m ON m.id=l.module_id WHERE m.course_id=c.id))::int END AS progress
        FROM courses c WHERE c.is_published ORDER BY c.created_at DESC
      `, [getUserId(req)]);
      return res.status(200).json(result.rows);
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }

  static async mine(req: Request, res: Response) {
    try {
      const id = getUserId(req);
      const result = await pool.query(`
        SELECT c.id,c.title,c.subtitle,c.description,c.category,c.level,c.thumbnail_url,c.price,e.enrolled_at,
          TRUE AS is_enrolled,
          (SELECT COUNT(*)::int FROM course_modules m WHERE m.course_id=c.id) AS module_count,
          (SELECT COUNT(*)::int FROM course_lessons l JOIN course_modules m ON m.id=l.module_id WHERE m.course_id=c.id) AS lesson_count,
          (SELECT COUNT(*)::int FROM course_lesson_progress p JOIN course_lessons l ON l.id=p.lesson_id JOIN course_modules m ON m.id=l.module_id WHERE m.course_id=c.id AND p.user_id=$1) AS completed_lessons
        FROM course_enrollments e JOIN courses c ON c.id=e.course_id WHERE e.user_id=$1 ORDER BY e.enrolled_at DESC
      `, [id]);
      return res.status(200).json(result.rows.map((course: any) => ({
        ...course,
        progress: Number(course.lesson_count) ? Math.round(Number(course.completed_lessons) * 100 / Number(course.lesson_count)) : 0,
      })));
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }

  static async get(req: Request, res: Response) {
    try {
      const course = await details(req.params.courseId, getUserId(req));
      return course ? res.status(200).json(course) : res.status(404).json({ error: 'Course not found' });
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }

  static async adminList(_req: Request, res: Response) {
    try {
      const result = await pool.query(`
        SELECT c.*,
          (SELECT COUNT(*)::int FROM course_enrollments e WHERE e.course_id=c.id) AS enrolled_count,
          (SELECT COUNT(*)::int FROM course_modules m WHERE m.course_id=c.id) AS module_count,
          (SELECT COUNT(*)::int FROM course_lessons l
            JOIN course_modules m ON m.id=l.module_id WHERE m.course_id=c.id) AS lesson_count
        FROM courses c ORDER BY c.updated_at DESC
      `);
      return res.status(200).json(result.rows);
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }

  static async adminGet(req: Request, res: Response) {
    try {
      const course = await details(req.params.courseId, null, true);
      if (!course) return res.status(404).json({ error: 'Course not found' });
      const modules = await pool.query(`
        SELECT m.*,COALESCE((SELECT jsonb_agg(to_jsonb(l) ORDER BY l.sort_order,l.created_at)
          FROM course_lessons l WHERE l.module_id=m.id),'[]'::jsonb) AS lessons
        FROM course_modules m WHERE m.course_id=$1 ORDER BY m.sort_order,m.created_at
      `, [req.params.courseId]);
      return res.status(200).json({
        ...course,
        modules: modules.rows.map((m: any) => ({
          id: m.id, title: m.title, description: m.description,
          topicPath: m.topic_path_json,
          quizTitle: m.quiz_title, quizPassMark: m.quiz_pass_mark, questions: m.quiz_json,
          lessons: m.lessons.map((l: any) => ({
            id: l.id, title: l.title, topic: l.topic, videoUrl: l.video_url,
            durationMinutes: l.duration_minutes, notes: l.notes, resources: l.resources_json,
          })),
        })),
      });
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }

  static async save(req: Request, res: Response) {
    const coverFile = (req as Request & { file?: Express.Multer.File }).file;
    let body = req.body;
    if (typeof req.body.course === 'string') {
      try {
        body = JSON.parse(req.body.course);
      } catch {
        if (coverFile) fs.unlink(coverFile.path, () => {});
        return res.status(400).json({ error: 'Course data is invalid' });
      }
    }
    const error = validateCourse(body);
    if (error) {
      if (coverFile) fs.unlink(coverFile.path, () => {});
      return res.status(400).json({ error });
    }
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const values = [
        String(body.title).trim(), String(body.subtitle ?? '').trim(), String(body.description ?? '').trim(),
        String(body.category ?? '').trim(), String(body.level ?? 'সবার জন্য').trim(),
        coverFile
          ? `/uploads/${coverFile.filename}`
          : body.thumbnailUrl ? String(body.thumbnailUrl).trim() : null,
        Number(body.price ?? 0), Boolean(body.isPublished),
      ];
      let id = String(req.params.courseId ?? '');
      if (id) {
        const updated = await client.query(`
          UPDATE courses SET title=$1,subtitle=$2,description=$3,category=$4,level=$5,thumbnail_url=$6,
            price=$7,is_published=$8,updated_at=NOW() WHERE id=$9 RETURNING id
        `, [...values, id]);
        if (!updated.rows.length) {
          await client.query('ROLLBACK');
          return res.status(404).json({ error: 'Course not found' });
        }
      } else {
        const inserted = await client.query(`
          INSERT INTO courses (title,subtitle,description,category,level,thumbnail_url,price,is_published,created_by)
          VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING id
        `, [...values, getUserId(req)]);
        id = inserted.rows[0].id;
      }
      await saveTree(client, id, Array.isArray(body.modules) ? body.modules : []);
      await client.query('COMMIT');
      return res.status(req.params.courseId ? 200 : 201).json(await details(id, null, true));
    } catch (e: any) {
      await client.query('ROLLBACK');
      if (coverFile) fs.unlink(coverFile.path, () => {});
      return res.status(400).json({ error: e.message });
    } finally { client.release(); }
  }

  static async remove(req: Request, res: Response) {
    try {
      const result = await pool.query('DELETE FROM courses WHERE id=$1 RETURNING id', [req.params.courseId]);
      return result.rows.length ? res.status(200).json({ deleted: true }) : res.status(404).json({ error: 'Course not found' });
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }

  static async enroll(req: Request, res: Response) {
    try {
      const course = await pool.query('SELECT price FROM courses WHERE id=$1 AND is_published', [req.params.courseId]);
      if (!course.rows.length) return res.status(404).json({ error: 'Course not found' });
      if (Number(course.rows[0].price) > 0) return res.status(402).json({ error: 'Payment is required to enroll in this course' });
      await pool.query('INSERT INTO course_enrollments (course_id,user_id) VALUES ($1,$2) ON CONFLICT DO NOTHING', [req.params.courseId, getUserId(req)]);
      return res.status(200).json({ enrolled: true });
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }

  static async submitPayment(req: Request, res: Response) {
    const provider = String(req.body.provider ?? '').toLowerCase();
    const phone = String(req.body.paidFromNumber ?? '').replace(/[\s-]/g, '').replace(/^\+?88/, '');
    const transactionId = String(req.body.transactionId ?? '').trim().toUpperCase();
    if (!paymentProviders.includes(provider)) return res.status(400).json({ error: 'Choose bKash, Nagad, or Rocket' });
    if (!/^01[3-9]\d{8}$/.test(phone)) return res.status(400).json({ error: 'Enter a valid Bangladeshi mobile number' });
    if (!/^[A-Z0-9-]{5,64}$/.test(transactionId)) return res.status(400).json({ error: 'Enter a valid transaction ID' });
    try {
      const course = await pool.query('SELECT price FROM courses WHERE id=$1 AND is_published', [req.params.courseId]);
      if (!course.rows.length) return res.status(404).json({ error: 'Course not found' });
      const amount = Number(course.rows[0].price);
      if (amount <= 0) return res.status(400).json({ error: 'This course is free; use free enrollment instead' });
      const inserted = await pool.query(`
        INSERT INTO course_payment_requests (course_id,user_id,provider,receiver_number,amount,paid_from_number,transaction_id)
        SELECT $1,$2,$3,$4,$5,$6,$7 WHERE NOT EXISTS (
          SELECT 1 FROM course_enrollments WHERE course_id=$1 AND user_id=$2
        ) RETURNING id,course_id,provider,amount,status,created_at
      `, [req.params.courseId, getUserId(req), provider, paymentReceiver, amount, phone, transactionId]);
      return inserted.rows.length
        ? res.status(201).json(inserted.rows[0])
        : res.status(409).json({ error: 'You are already enrolled in this course' });
    } catch (error: any) {
      return res.status(error.code === '23505' ? 409 : 500).json({ error: error.code === '23505' ? 'This transaction ID or pending payment request already exists' : 'Could not submit payment details' });
    }
  }

  static async adminPayments(_req: Request, res: Response) {
    try {
      const result = await pool.query(`
        SELECT p.*,c.title AS course_title,COALESCE(u.display_name,'শিক্ষার্থী') AS student_name,
          u.phone_number AS student_phone,COALESCE(r.display_name,'') AS reviewer_name
        FROM course_payment_requests p JOIN courses c ON c.id=p.course_id JOIN users u ON u.id=p.user_id
        LEFT JOIN users r ON r.id=p.reviewed_by
        ORDER BY CASE WHEN p.status='pending' THEN 0 ELSE 1 END,p.created_at DESC
      `);
      return res.status(200).json(result.rows);
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }

  static async reviewPayment(req: Request, res: Response) {
    const { status, reviewNote = '' } = req.body;
    if (!['approved', 'failed'].includes(status)) return res.status(400).json({ error: 'Payment status must be approved or failed' });
    if (status === 'failed' && !String(reviewNote).trim()) return res.status(400).json({ error: 'Add a reason when marking payment failed' });
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      const existing = await client.query('SELECT * FROM course_payment_requests WHERE id=$1 FOR UPDATE', [req.params.paymentId]);
      if (!existing.rows.length) {
        await client.query('ROLLBACK');
        return res.status(404).json({ error: 'Payment request not found' });
      }
      if (existing.rows[0].status !== 'pending') {
        await client.query('ROLLBACK');
        return res.status(409).json({ error: 'Only pending payments can be reviewed' });
      }
      const payment = await client.query(`
        UPDATE course_payment_requests SET status=$1,review_note=$2,reviewed_by=$3,reviewed_at=NOW()
        WHERE id=$4 RETURNING *
      `, [status, status === 'failed' ? String(reviewNote).trim() : null, getUserId(req), req.params.paymentId]);
      if (status === 'approved') {
        await client.query('INSERT INTO course_enrollments (course_id,user_id) VALUES ($1,$2) ON CONFLICT DO NOTHING', [existing.rows[0].course_id, existing.rows[0].user_id]);
      }
      await client.query('COMMIT');
      return res.status(200).json(payment.rows[0]);
    } catch (error: any) {
      await client.query('ROLLBACK');
      return res.status(500).json({ error: 'Could not review payment request' });
    } finally { client.release(); }
  }

  static async completeLesson(req: Request, res: Response) {
    try {
      const result = await pool.query(`
        INSERT INTO course_lesson_progress (lesson_id,user_id)
        SELECT l.id,$2 FROM course_lessons l JOIN course_modules m ON m.id=l.module_id
        JOIN course_enrollments e ON e.course_id=m.course_id AND e.user_id=$2 WHERE l.id=$1
        ON CONFLICT (lesson_id,user_id) DO UPDATE SET completed_at=NOW() RETURNING completed_at
      `, [req.params.lessonId, getUserId(req)]);
      return result.rows.length ? res.status(200).json({ completed: true }) : res.status(403).json({ error: 'Enroll in the course before completing lessons' });
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }

  static async submitQuiz(req: Request, res: Response) {
    const answers = req.body.answers;
    if (!answers || typeof answers !== 'object' || Array.isArray(answers)) return res.status(400).json({ error: 'Answers must be an object' });
    try {
      const found = await pool.query(`
        SELECT m.* FROM course_modules m JOIN course_enrollments e ON e.course_id=m.course_id AND e.user_id=$2
        WHERE m.id=$1
      `, [req.params.moduleId, getUserId(req)]);
      if (!found.rows.length) return res.status(403).json({ error: 'Enroll in the course before taking this exam' });
      const questions = Array.isArray(found.rows[0].quiz_json) ? found.rows[0].quiz_json : [];
      if (!questions.length) return res.status(404).json({ error: 'This module has no exam' });
      const correctCount = questions.reduce((n: number, q: any, i: number) => n + (Number(answers[i]) === Number(q.correctIndex) ? 1 : 0), 0);
      const score = Math.round(correctCount * 100 / questions.length);
      const passed = score >= Number(found.rows[0].quiz_pass_mark);
      const attempt = await pool.query(`
        INSERT INTO course_quiz_attempts (module_id,user_id,score,total_questions,passed,answers_json)
        VALUES ($1,$2,$3,$4,$5,$6::jsonb) RETURNING id,score,total_questions,passed,submitted_at
      `, [req.params.moduleId, getUserId(req), score, questions.length, passed, JSON.stringify(answers)]);
      return res.status(200).json({ ...attempt.rows[0], correctCount, questions });
    } catch (error: any) { return res.status(500).json({ error: error.message }); }
  }
}
import { Request, Response } from 'express';
import bcrypt from 'bcrypt';
import { pool } from '../config/db';

export class UserManagementController {
  static async list(req: Request, res: Response) {
    try {
      const search = typeof req.query.search === 'string' ? req.query.search.trim() : '';
      const role = typeof req.query.role === 'string' ? req.query.role.trim() : '';
      const values: any[] = [];
      const filters: string[] = [];

      if (search) {
        values.push(`%${search}%`);
        filters.push(`(u.phone_number ILIKE $${values.length} OR u.email ILIKE $${values.length} OR u.display_name ILIKE $${values.length})`);
      }
      if (role === 'student' || role === 'admin') {
        values.push(role);
        filters.push(role === 'admin'
          ? `u.role = $${values.length}`
          : `(u.role = $${values.length} OR u.role = 'user')`);
      }

      const result = await pool.query(`
        SELECT u.id::text,
               u.phone_number, u.email, u.display_name, u.role,
               u.profile_image_url, u.preparation_categories,
               u.notifications_enabled, u.preferred_language,
               u.institution_type, u.institution_name, u.location,
               u.created_at,
               COALESCE((
                 SELECT JSON_AGG(batch_row ORDER BY batch_row.enrolled_at DESC)
                 FROM (
                   SELECT b.id::text AS id, b.name, b.exam_type, b.is_published,
                          en.enrolled_at AS enrolled_at
                   FROM exam_batch_enrollments en
                   JOIN exam_batches b ON b.id = en.batch_id
                   WHERE en.user_id = u.id
                 ) batch_row
               ), '[]'::json) AS batches,
               COALESCE((
                 SELECT JSON_AGG(attempt_row ORDER BY attempt_row.submitted_at DESC)
                 FROM (
                   SELECT a.id::text, a.exam_id::text, e.title AS exam_title,
                          a.score, a.correct_count, a.wrong_count, a.rank,
                          a.submitted_at
                   FROM user_exam_attempts a
                   JOIN exams e ON e.id = a.exam_id
                   WHERE a.user_id = u.id
                 ) attempt_row
               ), '[]'::json) AS exams,
               (
                 SELECT COUNT(*)::int FROM user_exam_attempts a WHERE a.user_id = u.id
               ) AS exam_count
        FROM users u
        ${filters.length ? `WHERE ${filters.join(' AND ')}` : ''}
        ORDER BY u.created_at DESC NULLS LAST, u.display_name ASC
      `, values);
      return res.status(200).json(result.rows);
    } catch (error: any) {
      return res.status(500).json({ error: error.message });
    }
  }

  static async create(req: Request, res: Response) {
    const { phoneNumber, email, displayName, role = 'student', password,
      profileImageUrl, preparationCategories, notificationsEnabled,
      preferredLanguage, institutionType, institutionName, location } = req.body;
    if (!phoneNumber && !email) return res.status(400).json({ error: 'Phone number or email is required' });
    if (!password || password.length < 4) return res.status(400).json({ error: 'Password must be at least 4 characters' });

    try {
      const passwordHash = await bcrypt.hash(password, 12);
      const accountRole = role === 'admin' ? 'admin' : 'student';
      const result = await pool.query(`
        INSERT INTO users (
          phone_number, email, display_name, password_hash, role,
          profile_image_url, preparation_categories, notifications_enabled,
          preferred_language, institution_type, institution_name, location
        ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
        RETURNING id::text, phone_number, email, display_name, role, created_at
      `, [phoneNumber || null, email || null, displayName?.trim() || 'Biddyan User', passwordHash,
        accountRole, profileImageUrl || null, Array.isArray(preparationCategories) ? preparationCategories : [],
        notificationsEnabled ?? true, preferredLanguage || 'বাংলা', institutionType || null,
        institutionName || null, location || null]);
      return res.status(201).json(result.rows[0]);
    } catch (error: any) {
      if (error.code === '23505') return res.status(409).json({ error: 'This phone number or email is already in use' });
      return res.status(500).json({ error: error.message });
    }
  }

  static async update(req: Request, res: Response) {
    const userId = req.params.userId;
    const { phoneNumber, email, displayName, role, password,
      profileImageUrl, preparationCategories, notificationsEnabled,
      preferredLanguage, institutionType, institutionName, location } = req.body;

    try {
      const passwordHash = password ? await bcrypt.hash(password, 12) : null;
      const accountRole = role === 'admin' ? 'admin' : role === 'student' || role === 'user' ? 'student' : null;
      const result = await pool.query(`
        UPDATE users SET
          phone_number = COALESCE($1, phone_number),
          email = COALESCE($2, email),
          display_name = COALESCE($3, display_name),
          role = COALESCE($4, role),
          password_hash = COALESCE($5, password_hash),
          profile_image_url = COALESCE($6, profile_image_url),
          preparation_categories = COALESCE($7, preparation_categories),
          notifications_enabled = COALESCE($8, notifications_enabled),
          preferred_language = COALESCE($9, preferred_language),
          institution_type = COALESCE($10, institution_type),
          institution_name = COALESCE($11, institution_name),
          location = COALESCE($12, location)
        WHERE id = $13
        RETURNING id::text, phone_number, email, display_name, role,
                  profile_image_url, preparation_categories,
                  notifications_enabled, preferred_language,
                  institution_type, institution_name, location
      `, [phoneNumber?.trim() || null, email?.trim() || null, displayName?.trim() || null,
        accountRole, passwordHash, profileImageUrl || null,
        Array.isArray(preparationCategories) ? preparationCategories : null,
        typeof notificationsEnabled === 'boolean' ? notificationsEnabled : null,
        preferredLanguage || null, institutionType || null, institutionName || null, location || null,
        userId]);
      if (result.rows.length === 0) return res.status(404).json({ error: 'User not found' });
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      if (error.code === '23505') return res.status(409).json({ error: 'This phone number or email is already in use' });
      return res.status(500).json({ error: error.message });
    }
  }

  static async remove(req: Request, res: Response) {
    try {
      const result = await pool.query('DELETE FROM users WHERE id = $1 RETURNING id::text', [req.params.userId]);
      if (result.rows.length === 0) return res.status(404).json({ error: 'User not found' });
      return res.status(200).json({ deleted: true, id: result.rows[0].id });
    } catch (error: any) {
      if (error.code === '23503') return res.status(409).json({ error: 'User has related records and cannot be deleted. Edit the account instead.' });
      return res.status(500).json({ error: error.message });
    }
  }
}

import { Request, Response } from 'express';
import { pool } from '../config/db';
import { AuthenticatedRequest } from '../middleware/auth';

export class NotificationController {
  static async list(req: Request, res: Response) {
    try {
      const auth = (req as AuthenticatedRequest).auth;
      const result = auth?.role === 'admin'
        ? await pool.query(
          `SELECT id, title, message, category, target_category AS "targetCategory",
                  button_label AS "buttonLabel", button_url AS "buttonUrl",
                  created_at AS "createdAt"
           FROM notifications
           ORDER BY created_at DESC;`,
        )
        : await pool.query(
          `SELECT id, title, message, category, target_category AS "targetCategory",
                  button_label AS "buttonLabel", button_url AS "buttonUrl",
                  created_at AS "createdAt"
           FROM notifications
           WHERE target_category IS NULL
              OR target_category = ANY(COALESCE(
                   (SELECT preparation_categories FROM users WHERE id = $1),
                   ARRAY[]::TEXT[]
                 ))
           ORDER BY created_at DESC;`,
          [auth?.userId ?? null],
        );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing notifications:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async create(req: Request, res: Response) {
    const title = typeof req.body.title === 'string' ? req.body.title.trim() : '';
    const message = typeof req.body.message === 'string' ? req.body.message.trim() : '';
    const targetCategory = typeof req.body.targetCategory === 'string'
      ? req.body.targetCategory.trim() || null
      : null;
    const buttonLabel = typeof req.body.buttonLabel === 'string'
      ? req.body.buttonLabel.trim() || null
      : null;
    const buttonUrl = typeof req.body.buttonUrl === 'string'
      ? req.body.buttonUrl.trim() || null
      : null;
    if (!title || !message) {
      return res.status(400).json({ error: 'Title and message are required' });
    }
    if ((buttonLabel === null) !== (buttonUrl === null)) {
      return res.status(400).json({ error: 'Button label and URL must be provided together' });
    }
    if (buttonUrl !== null) {
      try {
        const url = new URL(buttonUrl);
        if (url.protocol !== 'http:' && url.protocol !== 'https:') throw new Error();
      } catch (_) {
        return res.status(400).json({ error: 'Button URL must be a valid HTTP or HTTPS URL' });
      }
    }

    try {
      const result = await pool.query(
        `INSERT INTO notifications (
           title, message, category, target_category, button_label, button_url
         )
         VALUES ($1, $2, COALESCE($3, 'সাধারণ'), $3, $4, $5)
         RETURNING id, title, message, category, target_category AS "targetCategory",
                   button_label AS "buttonLabel", button_url AS "buttonUrl",
                   created_at AS "createdAt";`,
        [title, message, targetCategory, buttonLabel, buttonUrl],
      );
      return res.status(201).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error creating notification:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async remove(req: Request, res: Response) {
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(req.params.id)) {
      return res.status(400).json({ error: 'Invalid notification id' });
    }

    try {
      const result = await pool.query('DELETE FROM notifications WHERE id = $1 RETURNING id;', [req.params.id]);
      if (result.rowCount === 0) {
        return res.status(404).json({ error: 'Notification not found' });
      }
      return res.status(200).json({ message: 'Notification deleted' });
    } catch (error: any) {
      console.error('Error deleting notification:', error);
      return res.status(500).json({ error: error.message });
    }
  }
}
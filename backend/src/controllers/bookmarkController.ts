import { Request, Response } from 'express';
import { pool } from '../config/db';
import { AuthenticatedRequest } from '../middleware/auth';

const itemTypes = ['question', 'learning_content'] as const;
type BookmarkItemType = (typeof itemTypes)[number];

function parseItemType(value: unknown): BookmarkItemType | null {
  return typeof value === 'string' && itemTypes.includes(value as BookmarkItemType)
    ? (value as BookmarkItemType)
    : null;
}

function parseItemId(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  const itemId = value.trim();
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(itemId)
    ? itemId
    : null;
}

export class BookmarkController {
  static async list(req: Request, res: Response) {
    const itemType = req.query.itemType;
    if (itemType !== undefined && !parseItemType(itemType)) {
      return res.status(400).json({ error: 'Unsupported bookmark itemType' });
    }

    try {
      const userId = (req as AuthenticatedRequest).auth!.userId;
      const result = await pool.query(
        `SELECT item_type, item_id
         FROM user_bookmarks
         WHERE user_id = $1
           AND ($2::text IS NULL OR item_type = $2)
           AND ((item_type = 'question' AND EXISTS (
                  SELECT 1 FROM questions WHERE id = user_bookmarks.item_id::uuid
                )) OR (item_type = 'learning_content' AND EXISTS (
                  SELECT 1 FROM learning_content WHERE id = user_bookmarks.item_id::uuid
                )))
         ORDER BY created_at DESC`,
        [userId, itemType ?? null],
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing bookmarks:', error);
      return res.status(500).json({ error: 'Could not load bookmarks' });
    }
  }

  static async add(req: Request, res: Response) {
    const itemType = parseItemType(req.body?.itemType);
    const itemId = parseItemId(req.body?.itemId);
    if (!itemType || !itemId) {
      return res.status(400).json({ error: 'Valid itemType and itemId are required' });
    }

    try {
      const userId = (req as AuthenticatedRequest).auth!.userId;
      const table = itemType === 'question' ? 'questions' : 'learning_content';
      const item = await pool.query(`SELECT 1 FROM ${table} WHERE id = $1`, [itemId]);
      if (item.rowCount === 0) {
        return res.status(404).json({ error: 'Bookmark item not found' });
      }

      await pool.query(
        `INSERT INTO user_bookmarks (user_id, item_type, item_id)
         VALUES ($1, $2, $3)
         ON CONFLICT (user_id, item_type, item_id) DO NOTHING`,
        [userId, itemType, itemId],
      );
      return res.status(204).send();
    } catch (error: any) {
      console.error('Error saving bookmark:', error);
      return res.status(500).json({ error: 'Could not save bookmark' });
    }
  }

  static async remove(req: Request, res: Response) {
    const itemType = parseItemType(req.params.itemType);
    const itemId = parseItemId(req.params.itemId);
    if (!itemType || !itemId) {
      return res.status(400).json({ error: 'Valid itemType and itemId are required' });
    }

    try {
      const userId = (req as AuthenticatedRequest).auth!.userId;
      await pool.query(
        `DELETE FROM user_bookmarks
         WHERE user_id = $1 AND item_type = $2 AND item_id = $3`,
        [userId, itemType, itemId],
      );
      return res.status(204).send();
    } catch (error: any) {
      console.error('Error removing bookmark:', error);
      return res.status(500).json({ error: 'Could not remove bookmark' });
    }
  }
}
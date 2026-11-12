import { Request, Response } from 'express';
import { pool } from '../config/db';

function normalizeVideoUrl(value: unknown): string | null {
  if (typeof value !== 'string') return null;
  try {
    const url = new URL(value.trim());
    const host = url.hostname.toLowerCase();
    const supportedHost = host === 'youtu.be' ||
      host === 'youtube.com' || host.endsWith('.youtube.com') ||
      host === 'youtube-nocookie.com' || host.endsWith('.youtube-nocookie.com') ||
      host === 'fb.watch' || host.endsWith('.fb.watch') ||
      host === 'facebook.com' || host.endsWith('.facebook.com');
    if (url.protocol !== 'https:' || !supportedHost) return null;
    return url.toString();
  } catch {
    return null;
  }
}

async function validateVideoTopic(topicId: unknown) {
  if (typeof topicId !== 'string') return false;
  const result = await pool.query(
    "SELECT 1 FROM topics WHERE id = $1 AND question_type = 'video';",
    [topicId],
  );
  return result.rows.length > 0;
}

export class TopicVideoController {
  static async list(req: Request, res: Response) {
    const topicId = typeof req.query.topicId === 'string' ? req.query.topicId : null;
    try {
      const result = await pool.query(
        `SELECT video.id, video.topic_id AS "topicId", topic.name AS "topicName",
                video.title, video.video_url AS "videoUrl",
                video.created_at AS "createdAt"
         FROM topic_videos video
         JOIN topics topic ON topic.id = video.topic_id
         WHERE topic.question_type = 'video'
           AND ($1::uuid IS NULL OR video.topic_id = $1)
         ORDER BY topic.sort_order, topic.name, video.created_at, video.title;`,
        [topicId],
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing topic videos:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async create(req: Request, res: Response) {
    const topicId = req.body.topicId;
    const title = typeof req.body.title === 'string' ? req.body.title.trim() : '';
    const videoUrl = normalizeVideoUrl(req.body.videoUrl);
    if (!title || title.length > 255) {
      return res.status(400).json({ error: 'ভিডিওর নাম ১ থেকে ২৫৫ অক্ষরের মধ্যে দিন' });
    }
    if (!videoUrl) {
      return res.status(400).json({ error: 'শুধু HTTPS YouTube বা Facebook video link দিন' });
    }
    try {
      if (!await validateVideoTopic(topicId)) {
        return res.status(400).json({ error: 'একটি Video type topic/subtopic নির্বাচন করুন' });
      }
      const result = await pool.query(
        `INSERT INTO topic_videos (topic_id, title, video_url)
         VALUES ($1, $2, $3)
         RETURNING id, topic_id AS "topicId", title,
                   video_url AS "videoUrl", created_at AS "createdAt";`,
        [topicId, title, videoUrl],
      );
      return res.status(201).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error creating topic video:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async update(req: Request, res: Response) {
    const topicId = req.body.topicId;
    const title = typeof req.body.title === 'string' ? req.body.title.trim() : '';
    const videoUrl = normalizeVideoUrl(req.body.videoUrl);
    if (!title || title.length > 255 || !videoUrl) {
      return res.status(400).json({ error: 'ভিডিওর নাম এবং HTTPS YouTube/Facebook link দিন' });
    }
    try {
      if (!await validateVideoTopic(topicId)) {
        return res.status(400).json({ error: 'একটি Video type topic/subtopic নির্বাচন করুন' });
      }
      const result = await pool.query(
        `UPDATE topic_videos
         SET topic_id = $1, title = $2, video_url = $3, updated_at = NOW()
         WHERE id = $4
         RETURNING id, topic_id AS "topicId", title,
                   video_url AS "videoUrl", created_at AS "createdAt";`,
        [topicId, title, videoUrl, req.params.id],
      );
      if (result.rows.length === 0) return res.status(404).json({ error: 'ভিডিও পাওয়া যায়নি' });
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error updating topic video:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async remove(req: Request, res: Response) {
    try {
      const result = await pool.query(
        'DELETE FROM topic_videos WHERE id = $1 RETURNING id;',
        [req.params.id],
      );
      if (result.rows.length === 0) return res.status(404).json({ error: 'ভিডিও পাওয়া যায়নি' });
      return res.status(200).json({ message: 'ভিডিও মুছে ফেলা হয়েছে' });
    } catch (error: any) {
      console.error('Error deleting topic video:', error);
      return res.status(500).json({ error: error.message });
    }
  }
}

import { Request, Response } from 'express';
import fs from 'fs';
import path from 'path';
import multer from 'multer';
import { pool } from '../config/db';

const uploadDirectory = path.resolve(process.cwd(), 'uploads');
fs.mkdirSync(uploadDirectory, { recursive: true });

export const publicationUpload = multer({
  storage: multer.diskStorage({
    destination: uploadDirectory,
    filename: (_req, file, callback) => {
      const extension = file.fieldname === 'pdf'
        ? '.pdf'
        : path.extname(file.originalname).toLowerCase();
      callback(null, `${Date.now()}-${Math.random().toString(36).slice(2)}${extension}`);
    },
  }),
  limits: { fileSize: 20 * 1024 * 1024, files: 12 },
  fileFilter: (_req, file, callback) => {
    const extension = path.extname(file.originalname).toLowerCase();
    const isPdf = file.fieldname === 'pdf' &&
      file.mimetype === 'application/pdf' && extension === '.pdf';
    const isImage = ['featureImage', 'images'].includes(file.fieldname) &&
      file.mimetype.startsWith('image/') &&
      ['.jpg', '.jpeg', '.png'].includes(extension);
    if (!isPdf && !isImage) {
      callback(new Error('PDF and JPG, JPEG, or PNG image files are allowed'));
      return;
    }
    callback(null, true);
  },
});

export class PublicationController {
  static async getById(req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT id, type, title, summary, content, image_urls, website_url, apply_url,
          CASE WHEN pdf_url IS NULL OR pdf_url = '' THEN NULL
            ELSE '/api/publications/' || id::text || '/pdf' END AS pdf_url,
          published_at
         FROM publications WHERE id = $1;`,
        [req.params.id],
      );
      if (result.rowCount === 0) {
        return res.status(404).json({ error: 'Publication not found' });
      }
      return res.status(200).json(result.rows[0]);
    } catch (error: any) {
      console.error('Error loading publication:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async list(_req: Request, res: Response) {
    try {
      const result = await pool.query(
        `SELECT id, type, title, summary, content, image_urls, website_url, apply_url,
          CASE WHEN pdf_url IS NULL OR pdf_url = '' THEN NULL
            ELSE '/api/publications/' || id::text || '/pdf' END AS pdf_url,
          published_at
         FROM publications
         ORDER BY published_at DESC, created_at DESC;`,
      );
      return res.status(200).json(result.rows);
    } catch (error: any) {
      console.error('Error listing publications:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async create(req: Request, res: Response) {
    const type = typeof req.body.type === 'string' ? req.body.type : '';
    const title = typeof req.body.title === 'string' ? req.body.title.trim() : '';
    const summary = typeof req.body.summary === 'string' ? req.body.summary.trim() : '';
    const content = typeof req.body.content === 'string' ? req.body.content.trim() : '';
    const websiteUrl = typeof req.body.websiteUrl === 'string' ? req.body.websiteUrl.trim() : '';
    const applyUrl = typeof req.body.applyUrl === 'string' ? req.body.applyUrl.trim() : '';
    const publishedAt = typeof req.body.publishedAt === 'string' ? req.body.publishedAt : '';
    const files = (req.files ?? {}) as Record<string, Express.Multer.File[]>;
    const pdf = files.pdf?.[0];
    const featureImage = files.featureImage?.[0];
    const images = files.images ?? [];
    const allFiles = [...(files.pdf ?? []), ...(files.featureImage ?? []), ...images];
    const validUrl = (value: string) => {
      if (!value) return true;
      try {
        return ['http:', 'https:'].includes(new URL(value).protocol);
      } catch {
        return false;
      }
    };

    if (!['job', 'routine', 'result'].includes(type) || !title || !summary || !content || !publishedAt ||
      images.length + (featureImage ? 1 : 0) > 10 ||
      [...(featureImage ? [featureImage] : []), ...images].some((file) => file.size > 8 * 1024 * 1024) ||
      !validUrl(websiteUrl) || !validUrl(applyUrl)) {
      allFiles.forEach((file) => fs.unlink(file.path, () => {}));
      return res.status(400).json({ error: 'Type, title, summary, details, date, valid links, and at most 10 images are required' });
    }

    try {
      const imageUrls = [
        ...(featureImage ? [`/uploads/${featureImage.filename}`] : []),
        ...images.map((file) => `/uploads/${file.filename}`),
      ];
      const result = await pool.query(
        `INSERT INTO publications
           (type, title, summary, content, image_urls, website_url, apply_url, pdf_url, published_at)
         VALUES ($1, $2, $3, $4, $5::jsonb, $6, $7, $8, $9)
         RETURNING id, type, title, summary, content, image_urls, website_url, apply_url,
                   CASE WHEN pdf_url IS NULL OR pdf_url = '' THEN NULL
                     ELSE '/api/publications/' || id::text || '/pdf' END AS pdf_url,
                   published_at;`,
        [type, title, summary, content, JSON.stringify(imageUrls), websiteUrl || null,
          applyUrl || null, pdf ? `/uploads/${pdf.filename}` : null, publishedAt],
      );
      return res.status(201).json(result.rows[0]);
    } catch (error: any) {
      allFiles.forEach((file) => fs.unlink(file.path, () => {}));
      console.error('Error creating publication:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async pdf(req: Request, res: Response) {
    try {
      const result = await pool.query(
        'SELECT pdf_url FROM publications WHERE id = $1;',
        [req.params.id],
      );
      if (result.rowCount === 0) return res.status(404).json({ error: 'Publication not found' });

      if (!result.rows[0].pdf_url) {
        return res.status(404).json({ error: 'Publication has no PDF' });
      }

      const filePath = path.join(uploadDirectory, path.basename(result.rows[0].pdf_url));
      return res.sendFile(filePath, { headers: { 'Content-Type': 'application/pdf' } });
    } catch (error: any) {
      console.error('Error serving publication PDF:', error);
      return res.status(500).json({ error: error.message });
    }
  }

  static async remove(req: Request, res: Response) {
    try {
      const result = await pool.query(
        'DELETE FROM publications WHERE id = $1 RETURNING pdf_url, image_urls;',
        [req.params.id],
      );
      if (result.rowCount === 0) return res.status(404).json({ error: 'Publication not found' });

      const imageUrls = Array.isArray(result.rows[0].image_urls)
        ? result.rows[0].image_urls
        : [];
      for (const url of [result.rows[0].pdf_url, ...imageUrls]) {
        if (typeof url !== 'string' || !url.startsWith('/uploads/')) continue;
        const filePath = path.resolve(process.cwd(), url.replace(/^\/+/, ''));
        if (filePath.startsWith(`${uploadDirectory}${path.sep}`)) {
          fs.unlink(filePath, () => {});
        }
      }
      return res.status(200).json({ message: 'Publication deleted' });
    } catch (error: any) {
      console.error('Error deleting publication:', error);
      return res.status(500).json({ error: error.message });
    }
  }
}
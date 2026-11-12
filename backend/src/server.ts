import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import path from 'path';
import apiRoutes from './routes/api';
import { pool } from './config/db';
import { redisClient } from './config/redis';
import { AuthController } from './controllers/authController';

dotenv.config();

const app = express();
const PORT = process.env.PORT || 5000;

// Enable CORS for all requests (crucial for Flutter Web client access)
app.use(cors({
  origin: '*',
  methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization']
}));

app.use(express.json({ limit: '8mb' }));
app.use('/uploads', express.static(path.resolve(process.cwd(), 'uploads')));

// Application API routes
app.use('/api', apiRoutes);

app.get('/', (_req, res) => {
  res.status(200).set('Content-Type', 'text/html').end('Biddyan API is running');
});

// Health check endpoint
app.get('/health', async (req, res) => {
  try {
    // Check Postgres Connection
    await pool.query('SELECT 1');
    // Redis may be unavailable on shared hosting; do not let its reconnects hang health checks.
    const redisPing = await new Promise<string>((resolve) => {
      const timeout = setTimeout(() => resolve('TIMEOUT'), 2000);
      redisClient.ping().then((result) => {
        clearTimeout(timeout);
        resolve(result);
      }).catch(() => {
        clearTimeout(timeout);
        resolve('UNAVAILABLE');
      });
    });
    const redisConnected = redisPing === 'PONG';

    return res.status(200).json({
      status: redisConnected ? 'healthy' : 'degraded',
      postgres: 'connected',
      redis: redisConnected ? 'connected' : 'unavailable',
      timestamp: new Date()
    });
  } catch (error: any) {
    return res.status(500).json({
      status: 'unhealthy',
      error: error.message,
      timestamp: new Date()
    });
  }
});

// Start listening
app.listen(PORT, async () => {
  try {
    await AuthController.ensureAdminAccount();
  } catch (error) {
    console.error('Could not provision admin account:', error);
  }
  console.log(`===============================================`);
  console.log(`🚀 Bidwaan Core Backend running on port ${PORT}`);
  console.log(`🔌 Database Pool initialized`);
  console.log(`⚡ Redis client online`);
  console.log(`===============================================`);
});

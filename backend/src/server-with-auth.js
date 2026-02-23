require('dotenv').config();
const express = require('express');
const cors = require('cors');
const helmet = require('helmet');

// Database connection
const pool = require('./src/config/database');

// Routes
const authRoutes = require('./src/routes/auth');

const app = express();

// Middleware
app.use(helmet());
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use(express.static('uploads'));

// Health check endpoint
app.get('/health', async (req, res) => {
  try {
    const result = await pool.query('SELECT NOW()');
    res.json({
      status: 'ok',
      timestamp: new Date().toISOString(),
      environment: process.env.NODE_ENV,
      database: 'connected'
    });
  } catch (err) {
    res.status(500).json({
      status: 'error',
      message: 'Database connection failed',
      error: err.message
    });
  }
});

// Test endpoint - check users in database
app.get('/api/v1/test', async (req, res) => {
  try {
    const result = await pool.query('SELECT COUNT(*) as user_count FROM users');
    res.json({
      message: 'Connected to Supabase!',
      users: result.rows[0].user_count,
      database: 'postgres'
    });
  } catch (err) {
    res.status(500).json({
      error: err.message
    });
  }
});

// API Routes
app.use('/api/v1/auth', authRoutes);

// 404 handler
app.use((req, res) => {
  res.status(404).json({
    success: false,
    message: 'Endpoint not found',
    path: req.path
  });
});

// Error handler middleware
app.use((err, req, res, next) => {
  console.error(err);
  res.status(500).json({
    success: false,
    error: 'Internal server error'
  });
});

// Start server
const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`✅ Server running on http://localhost:${PORT}`);
  console.log(`📊 Environment: ${process.env.NODE_ENV}`);
  console.log(`📝 API Routes:`);
  console.log(`   - POST /api/v1/auth/login`);
  console.log(`   - GET /api/v1/auth/me`);
  console.log(`   - GET /health`);
  console.log(`   - GET /api/v1/test`);
});

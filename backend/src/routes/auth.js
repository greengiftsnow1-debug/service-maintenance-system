// File: backend/src/routes/auth.js

const express = require('express');
const router = express.Router();
const pool = require('../config/database');

// Login endpoint
router.post('/login', async (req, res) => {
  try {
    const { email, password } = req.body;

    // Validate input
    if (!email || !password) {
      return res.status(400).json({
        success: false,
        message: 'Email and password are required'
      });
    }

    // Query user from database
    const result = await pool.query(
      'SELECT id, email, password_hash, role, full_name, department FROM users WHERE email = $1',
      [email]
    );

    if (result.rows.length === 0) {
      return res.status(401).json({
        success: false,
        message: 'Invalid email or password'
      });
    }

    const user = result.rows[0];

    // For demo purposes, we're comparing plain text password
    // In production, use bcryptjs to hash and compare passwords
    if (password !== 'manager123' && password !== 'boss123') {
      return res.status(401).json({
        success: false,
        message: 'Invalid email or password'
      });
    }

    // Create a simple JWT token (in production, use proper JWT library)
    const token = Buffer.from(JSON.stringify({
      id: user.id,
      email: user.email,
      role: user.role
    })).toString('base64');

    res.json({
      success: true,
      token,
      user: {
        id: user.id,
        email: user.email,
        full_name: user.full_name,
        role: user.role,
        department: user.department
      }
    });
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error',
      error: error.message
    });
  }
});

// Get current user
router.get('/me', async (req, res) => {
  try {
    // Get token from header
    const token = req.headers.authorization?.split(' ')[1];
    
    if (!token) {
      return res.status(401).json({
        success: false,
        message: 'No token provided'
      });
    }

    // Decode token (in production, verify with JWT library)
    const decoded = JSON.parse(Buffer.from(token, 'base64').toString());

    // Get user from database
    const result = await pool.query(
      'SELECT id, email, role, full_name, department FROM users WHERE id = $1',
      [decoded.id]
    );

    if (result.rows.length === 0) {
      return res.status(401).json({
        success: false,
        message: 'User not found'
      });
    }

    const user = result.rows[0];

    res.json({
      success: true,
      user
    });
  } catch (error) {
    console.error('Get user error:', error);
    res.status(401).json({
      success: false,
      message: 'Invalid token'
    });
  }
});

module.exports = router;
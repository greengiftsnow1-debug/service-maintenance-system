require('dotenv').config();
console.log('DB_HOST:', process.env.DB_HOST);
console.log('DB_PASSWORD:', process.env.DB_PASSWORD ? '***SET***' : '❌ NOT SET');
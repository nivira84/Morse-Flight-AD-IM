const mysql = require('mysql2');

const required = ['DB_HOST', 'DB_USER', 'DB_NAME'];
const missing = required.filter((key) => !process.env[key]);
if (missing.length) {
  throw new Error(`Missing database configuration: ${missing.join(', ')}. Check morse_flight_backend/.env.`);
}

const db = mysql.createPool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT || 3306),
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD || '',
  database: process.env.DB_NAME,
  waitForConnections: true,
  connectionLimit: 10,
  queueLimit: 0,
  enableKeepAlive: true,
  keepAliveInitialDelay: 0,
});

// Fail early with a useful message when MySQL is unavailable.
db.getConnection((error, connection) => {
  if (error) {
    console.error('MySQL connection failed:', error.message);
    console.error('Check that MySQL is running and your .env database settings are correct.');
    return;
  }
  console.log('Connected to Morse Flight database!');
  connection.release();
});

module.exports = db;

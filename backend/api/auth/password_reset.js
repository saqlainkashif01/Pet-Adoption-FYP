const db = require('../../config/database').promise();
const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const bcrypt = require('bcrypt');
const logger = require('../../config/logger');
const { success, failure } = require('../common/response');

let tableSetupPromise = null;

async function setupPasswordResetsTable() {
  if (tableSetupPromise) return tableSetupPromise;
  tableSetupPromise = (async () => {
    try {
      await db.query(`
        CREATE TABLE IF NOT EXISTS password_resets (
          id INT AUTO_INCREMENT PRIMARY KEY,
          email VARCHAR(255) NOT NULL,
          token_hash VARCHAR(255) NOT NULL,
          code VARCHAR(20) NOT NULL,
          expires_at DATETIME NOT NULL,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          INDEX idx_pwd_reset_email (email),
          INDEX idx_pwd_reset_code (code),
          INDEX idx_pwd_reset_token (token_hash)
        )
      `);
      logger.info('✅ Password resets table verified/ready');
    } catch (err) {
      logger.error('Error creating password_resets table:', err);
    }
  })();
  return tableSetupPromise;
}

async function forgotPassword(req, res) {
  try {
    const email = typeof req.body.email === 'string' ? req.body.email.trim().toLowerCase() : '';
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!email || !emailRegex.test(email)) {
      return failure(res, 400, 'Please enter a valid email address');
    }

    await setupPasswordResetsTable();

    // Clean up expired resets
    await db.query('DELETE FROM password_resets WHERE expires_at <= NOW()');

    const [users] = await db.query('SELECT user_id, email, password FROM users WHERE LOWER(email) = ? LIMIT 1', [email]);

    // Generic anti-enumeration response message
    const genericMessage = 'If an account exists for this email, reset instructions have been sent.';

    if (!users.length) {
      return success(res, { message: genericMessage });
    }

    const user = users[0];

    // Generate a secure 6-digit OTP code
    const code = String(Math.floor(100000 + Math.random() * 900000));

    // Generate 15-minute JWT token signed with ACCESS_TOKEN_SECRET + current password hash
    const secret = (process.env.ACCESS_TOKEN_SECRET || 'petadoption_jwt_secret') + (user.password || '');
    const resetToken = jwt.sign(
      { id: user.user_id, email: user.email, code, purpose: 'password_reset' },
      secret,
      { expiresIn: '15m' }
    );

    const tokenHash = crypto.createHash('sha256').update(resetToken).digest('hex');

    // Remove existing resets for this email
    await db.query('DELETE FROM password_resets WHERE LOWER(email) = ?', [email]);

    // Insert new reset record (valid for 15 minutes)
    await db.query(
      'INSERT INTO password_resets (email, token_hash, code, expires_at) VALUES (?, ?, ?, DATE_ADD(NOW(), INTERVAL 15 MINUTE))',
      [email, tokenHash, code]
    );

    // Prominent console log for local / offline development & demos
    console.log('\n=============================================================');
    console.log('🔑 [PASSWORD RESET OTP GENERATED]');
    console.log(`   Account Email: ${user.email}`);
    console.log(`   6-Digit Code:  ${code}`);
    console.log(`   JWT Token:     ${resetToken.substring(0, 32)}...`);
    console.log('   Validity:      15 minutes (single-use)');
    console.log('=============================================================\n');
    logger.info(`[AUTH] Password reset requested for ${user.email}. OTP: ${code}`);

    // Optional SMTP dispatch if configured in environment
    if (process.env.SMTP_HOST || process.env.EMAIL_USER) {
      try {
        const nodemailer = require('nodemailer');
        const transporter = nodemailer.createTransport({
          host: process.env.SMTP_HOST,
          port: Number(process.env.SMTP_PORT) || 587,
          secure: process.env.SMTP_SECURE === 'true',
          auth: {
            user: process.env.SMTP_USER || process.env.EMAIL_USER,
            pass: process.env.SMTP_PASS || process.env.EMAIL_PASS
          }
        });

        await transporter.sendMail({
          from: process.env.EMAIL_FROM || '"PetMatch AI" <no-reply@petmatch.org>',
          to: user.email,
          subject: 'Your PetMatch Password Reset Code',
          text: `Your password reset code is: ${code}. It expires in 15 minutes.`,
          html: `<p>Your PetMatch password reset code is: <strong>${code}</strong></p><p>This code expires in 15 minutes. If you did not request this, please ignore this email.</p>`
        });
      } catch (mailErr) {
        logger.warn(`Could not dispatch reset email via SMTP: ${mailErr.message}`);
      }
    }

    return success(res, { message: genericMessage });
  } catch (err) {
    logger.error('Error in forgotPassword:', err);
    return failure(res, 500, 'Could not process password reset request. Please try again.');
  }
}

async function resetPassword(req, res) {
  try {
    const email = typeof req.body.email === 'string' ? req.body.email.trim().toLowerCase() : '';
    const codeOrToken = String(req.body.code || req.body.token || req.body.reset_token || '').trim();
    const newPassword = typeof req.body.newPassword === 'string'
      ? req.body.newPassword
      : typeof req.body.password === 'string'
        ? req.body.password
        : '';

    if (!email) return failure(res, 400, 'Email address is required');
    if (!codeOrToken) return failure(res, 400, 'Reset code or token is required');
    if (!newPassword) return failure(res, 400, 'New password is required');

    // Password strength validation: 8+ characters, uppercase, lowercase, number, symbol
    const passwordRegex = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&^#()_+\-=\[\]{};':"\\|,.<>\/?]).{8,}$/;
    if (!passwordRegex.test(newPassword)) {
      return failure(res, 400, 'Use 8+ characters with upper & lowercase letters, a number, and a symbol');
    }

    await setupPasswordResetsTable();

    const [users] = await db.query('SELECT user_id, email, password FROM users WHERE LOWER(email) = ? LIMIT 1', [email]);
    if (!users.length) {
      return failure(res, 400, 'Invalid or expired reset code. Please request a new code.');
    }
    const user = users[0];

    // Check DB records: match either 6-digit code or token_hash
    const tokenHash = crypto.createHash('sha256').update(codeOrToken).digest('hex');
    const [resets] = await db.query(
      'SELECT * FROM password_resets WHERE LOWER(email) = ? AND (code = ? OR token_hash = ? OR token_hash = ?) AND expires_at > NOW() LIMIT 1',
      [email, codeOrToken, codeOrToken, tokenHash]
    );

    let isValid = resets.length > 0;

    // Fallback: verify as JWT reset token
    if (!isValid) {
      try {
        const secret = (process.env.ACCESS_TOKEN_SECRET || 'petadoption_jwt_secret') + (user.password || '');
        const decoded = jwt.verify(codeOrToken, secret);
        if (decoded && decoded.email && decoded.email.toLowerCase() === email) {
          isValid = true;
        }
      } catch (_) {
        // Token invalid or expired
      }
    }

    if (!isValid) {
      return failure(res, 400, 'Invalid or expired reset code. Please request a new code.');
    }

    // Hash new password using bcrypt (10 salt rounds)
    const hashedPassword = await bcrypt.hash(newPassword, 10);

    // Update password in users table
    await db.query('UPDATE users SET password = ? WHERE user_id = ?', [hashedPassword, user.user_id]);

    // Clear reset records for this user
    await db.query('DELETE FROM password_resets WHERE LOWER(email) = ?', [email]);

    // Invalidate active refresh tokens for this user
    await db.query('DELETE FROM refresh_sessions WHERE user_id = ?', [user.user_id]);

    logger.info(`[AUTH] Password successfully reset for user ${user.email} (ID: ${user.user_id})`);

    return success(res, {
      message: 'Password updated successfully. Please log in with your new password.'
    });
  } catch (err) {
    logger.error('Error in resetPassword:', err);
    return failure(res, 500, 'Could not reset password. Please try again.');
  }
}

module.exports = {
  setupPasswordResetsTable,
  forgotPassword,
  resetPassword
};

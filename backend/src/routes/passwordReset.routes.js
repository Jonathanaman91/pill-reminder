import crypto from 'node:crypto';
import bcrypt from 'bcryptjs';
import express, { Router } from 'express';
import { z } from 'zod';
import { config } from '../config.js';
import { query, withTransaction } from '../db.js';
import { HttpError } from '../errors.js';
import { limitPerIp } from '../middleware/rateLimit.js';
import { validateBody } from '../middleware/validate.js';
import { mailConfigured, resetEmail, sendMail } from '../services/mailer.js';
import { password } from './auth.routes.js';

/**
 * "Forgot password".
 *
 * 1. POST /api/v1/auth/forgot-password { email }
 *    If the email belongs to an active account, the server emails a link and
 *    a 6-digit code. The answer is the same either way, so nobody can use
 *    this form to find out who has an account.
 * 2. The user either
 *    - types the code in the app: POST /api/v1/auth/reset-password
 *      { email, code, newPassword }, or
 *    - opens the link: GET /reset-password?token=… shows a small web form,
 *      which posts to POST /reset-password.
 * 3. The new password is saved (bcrypt) and every session of the account is
 *    ended, so a phone that someone else had logged in to is signed out.
 *
 * Simply typing an email and a new password (with no email check) would let
 * anyone take over anyone's account, so it is deliberately not offered.
 */
export const passwordResetApiRouter = Router();
export const passwordResetPageRouter = Router();

const RESET_MINUTES = 30;
const MAX_CODE_TRIES = 5;

const sha256 = (value) => crypto.createHash('sha256').update(value).digest('hex');
// The code has only a million values, so it is hashed WITH the server secret
// and the row id: a copy of the database alone is not enough to guess it.
const codeHash = (resetId, code) =>
  crypto.createHmac('sha256', config.jwtAccessSecret).update(`${resetId}:${code}`).digest('hex');
const sameHash = (a, b) =>
  a.length === b.length && crypto.timingSafeEqual(Buffer.from(a), Buffer.from(b));

const email = z
  .string({ error: 'Enter your email.' })
  .trim()
  .toLowerCase()
  .email('Enter a valid email address.')
  .max(255);

const forgotSchema = z.object({ email });

const resetWithCodeSchema = z.object({
  email,
  code: z
    .string({ error: 'Enter the 6-digit code.' })
    .trim()
    .regex(/^\d{6}$/, 'Enter the 6-digit code from the email.'),
  newPassword: password,
});

const resetWithTokenSchema = z.object({
  token: z.string().min(20).max(200),
  newPassword: password,
});

const forgotLimit = limitPerIp({
  max: 5,
  windowMs: 15 * 60_000,
  message: 'Too many reset requests. Please wait 15 minutes and try again.',
});
const resetLimit = limitPerIp({
  max: 20,
  windowMs: 15 * 60_000,
  message: 'Too many tries. Please wait 15 minutes and try again.',
});

const SENT_MESSAGE =
  'If that email has an account, we have sent it a reset code and link. Check your inbox and spam folder.';

function baseUrl(req) {
  return config.publicBaseUrl || `${req.protocol}://${req.get('host')}`;
}

// ---------------------------------------------------------------------------
// Shared steps
// ---------------------------------------------------------------------------

/** Makes a new reset for the user (older unused ones stop working) and emails it. */
async function startReset(user, req) {
  // One email a minute per account is plenty; extra taps are quietly ignored.
  const recent = await query(
    `SELECT 1 FROM password_resets
     WHERE user_id = $1 AND created_at > now() - interval '1 minute'`,
    [user.id],
  );
  if (recent.rowCount > 0) return;

  const token = crypto.randomBytes(32).toString('base64url');
  const code = String(crypto.randomInt(0, 1_000_000)).padStart(6, '0');
  const id = crypto.randomUUID();

  await withTransaction(async (db) => {
    await db.query(
      'UPDATE password_resets SET used_at = now() WHERE user_id = $1 AND used_at IS NULL',
      [user.id],
    );
    await db.query(
      `INSERT INTO password_resets (id, user_id, token_hash, code_hash, expires_at)
       VALUES ($1, $2, $3, $4, now() + make_interval(mins => $5))`,
      [id, user.id, sha256(token), codeHash(id, code), RESET_MINUTES],
    );
  });

  const link = `${baseUrl(req)}/reset-password?token=${token}`;
  if (config.logResetLinks) {
    console.log(`[reset] ${user.email}: code ${code}, link ${link}`);
  }
  if (!mailConfigured()) {
    if (!config.logResetLinks) {
      console.warn('[reset] Email is not set up (BREVO_API_KEY / MAIL_FROM), so no reset email was sent.');
    }
    return;
  }
  const mail = resetEmail({ name: user.full_name, link, code, minutes: RESET_MINUTES });
  await sendMail({ to: user.email, ...mail });
}

/** Saves the new password, uses up the reset and ends every session. */
async function finishReset(db, reset, newPassword) {
  const hash = await bcrypt.hash(newPassword, 10);
  await db.query('UPDATE users SET password_hash = $2, updated_at = now() WHERE id = $1', [
    reset.user_id,
    hash,
  ]);
  await db.query('UPDATE password_resets SET used_at = now() WHERE user_id = $1 AND used_at IS NULL', [
    reset.user_id,
  ]);
  await db.query(
    'UPDATE refresh_tokens SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL',
    [reset.user_id],
  );
}

const EXPIRED = 'That code has expired or was already used. Ask for a new one.';

/** Resets with the token from the link. Returns false if the link no longer works. */
async function resetWithToken(token, newPassword) {
  return withTransaction(async (db) => {
    const { rows } = await db.query(
      `SELECT pr.* FROM password_resets pr JOIN users u ON u.id = pr.user_id
       WHERE pr.token_hash = $1 AND pr.used_at IS NULL AND pr.expires_at > now()
         AND u.status = 'active'
       FOR UPDATE OF pr`,
      [sha256(token)],
    );
    if (!rows[0]) return false;
    await finishReset(db, rows[0], newPassword);
    return true;
  });
}

// ---------------------------------------------------------------------------
// API for the app
// ---------------------------------------------------------------------------

// POST /api/v1/auth/forgot-password
passwordResetApiRouter.post('/forgot-password', forgotLimit, validateBody(forgotSchema), async (req, res) => {
  const { rows } = await query("SELECT * FROM users WHERE email = $1 AND status = 'active'", [
    req.body.email,
  ]);
  if (rows[0]) {
    // Not awaited: answering at once, whether or not the account exists,
    // keeps the reply time from giving the answer away.
    startReset(rows[0], req).catch((err) => console.error('[reset] Could not send the email:', err.message));
  }
  res.status(202).json({ message: SENT_MESSAGE });
});

// POST /api/v1/auth/reset-password — { email, code, newPassword } or { token, newPassword }
passwordResetApiRouter.post('/reset-password', resetLimit, async (req, res) => {
  const usesLink = typeof req.body?.token === 'string';
  // Throws a 422 with per-field messages when something is wrong.
  validateBody(usesLink ? resetWithTokenSchema : resetWithCodeSchema)(req, res, () => {});

  if (usesLink) {
    if (!(await resetWithToken(req.body.token, req.body.newPassword))) {
      throw new HttpError(400, 'This reset link has expired or was already used.');
    }
    return res.json({ message: 'Password changed. Log in with your new password.' });
  }

  const { email: address, code, newPassword } = req.body;

  const outcome = await withTransaction(async (db) => {
    const { rows } = await db.query(
      `SELECT pr.* FROM password_resets pr JOIN users u ON u.id = pr.user_id
       WHERE u.email = $1 AND u.status = 'active'
         AND pr.used_at IS NULL AND pr.expires_at > now()
       ORDER BY pr.created_at DESC LIMIT 1
       FOR UPDATE OF pr`,
      [address],
    );
    const reset = rows[0];
    if (!reset || reset.attempts >= MAX_CODE_TRIES) return 'expired';
    if (!sameHash(codeHash(reset.id, code), reset.code_hash)) {
      await db.query('UPDATE password_resets SET attempts = attempts + 1 WHERE id = $1', [reset.id]);
      return reset.attempts + 1 >= MAX_CODE_TRIES ? 'expired' : 'wrong';
    }
    await finishReset(db, reset, newPassword);
    return 'ok';
  });

  if (outcome === 'expired') throw new HttpError(400, EXPIRED, { code: EXPIRED });
  if (outcome === 'wrong') {
    throw new HttpError(400, 'That code is not right.', {
      code: 'That code is not right. Check the email and try again.',
    });
  }
  res.json({ message: 'Password changed. Log in with your new password.' });
});

// ---------------------------------------------------------------------------
// Web page opened from the email link (no JavaScript, so it works anywhere)
// ---------------------------------------------------------------------------

const escapeHtml = (s) =>
  String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

function page(res, status, body) {
  res
    .status(status)
    .set('Cache-Control', 'no-store')
    .type('html')
    .send(`<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="referrer" content="no-referrer">
<title>Reset password · Pill Reminder</title>
<style>
  body{margin:0;background:#F2F7F5;font-family:Roboto,Arial,sans-serif;color:#10201B}
  main{max-width:420px;margin:0 auto;padding:24px}
  .brand{background:linear-gradient(135deg,#0E9A75,#0A5F52);color:#fff;border-radius:16px;padding:20px 24px;font-size:22px;font-weight:700}
  .card{background:#fff;border-radius:16px;padding:24px;margin-top:16px}
  h1{font-size:22px;margin:0 0 8px} p{line-height:1.5;margin:0 0 16px}
  label{display:block;font-weight:600;margin:16px 0 6px}
  input{box-sizing:border-box;width:100%;padding:12px;border:1px solid #C7D6D0;border-radius:12px;font-size:16px}
  button{margin-top:24px;width:100%;padding:14px;border:0;border-radius:12px;font-size:16px;font-weight:600;color:#fff;background:linear-gradient(135deg,#0E9A75,#0A5F52)}
  .hint{color:#4B5E58;font-size:14px;margin-top:6px}
  .error{color:#B42318;font-weight:600}
  @media (prefers-color-scheme:dark){body{background:#0D1614;color:#E6F0EC}.card{background:#16211E}input{background:#0D1614;color:#E6F0EC;border-color:#2F403B}.hint{color:#9DB2AB}.error{color:#F97066}}
</style></head>
<body><main><div class="brand">Pill Reminder</div><div class="card">${body}</div></main></body></html>`);
}

const linkExpiredPage = (res) =>
  page(
    res,
    400,
    `<h1>This link no longer works</h1>
     <p>Reset links work once and only for ${RESET_MINUTES} minutes. Open the app, tap
     <b>Forgot password?</b> on the login screen and ask for a new one.</p>`,
  );

function formPage(res, token, error) {
  page(
    res,
    error ? 422 : 200,
    `<h1>Choose a new password</h1>
     <p>After this, log in to the app with your email and the new password.</p>
     ${error ? `<p class="error" role="alert">${escapeHtml(error)}</p>` : ''}
     <form method="post" action="/reset-password">
       <input type="hidden" name="token" value="${escapeHtml(token)}">
       <label for="pw">New password</label>
       <input id="pw" name="newPassword" type="password" autocomplete="new-password" required minlength="8" maxlength="72">
       <div class="hint">At least 8 characters, with a letter and a number.</div>
       <label for="pw2">Type it again</label>
       <input id="pw2" name="confirmPassword" type="password" autocomplete="new-password" required minlength="8" maxlength="72">
       <button type="submit">Save new password</button>
     </form>`,
  );
}

// GET /reset-password?token=…
passwordResetPageRouter.get('/reset-password', async (req, res) => {
  const token = typeof req.query.token === 'string' ? req.query.token : '';
  if (token.length < 20 || token.length > 200) return linkExpiredPage(res);
  const { rowCount } = await query(
    `SELECT 1 FROM password_resets pr JOIN users u ON u.id = pr.user_id
     WHERE pr.token_hash = $1 AND pr.used_at IS NULL AND pr.expires_at > now() AND u.status = 'active'`,
    [sha256(token)],
  );
  if (rowCount === 0) return linkExpiredPage(res);
  formPage(res, token);
});

// POST /reset-password (the form above)
passwordResetPageRouter.post(
  '/reset-password',
  resetLimit,
  express.urlencoded({ extended: false, limit: '10kb' }),
  async (req, res) => {
    const token = typeof req.body?.token === 'string' ? req.body.token : '';
    const newPassword = typeof req.body?.newPassword === 'string' ? req.body.newPassword : '';
    if (token.length < 20 || token.length > 200) return linkExpiredPage(res);
    if (newPassword !== req.body?.confirmPassword) return formPage(res, token, 'The two passwords don’t match.');
    const check = password.safeParse(newPassword);
    if (!check.success) return formPage(res, token, check.error.issues[0].message);

    if (!(await resetWithToken(token, newPassword))) return linkExpiredPage(res);
    page(
      res,
      200,
      `<h1>Password changed</h1>
       <p>Open Pill Reminder and log in with your email and the new password.
       For your safety, every phone that was logged in to this account has been logged out.</p>`,
    );
  },
);

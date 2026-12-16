import { Router } from 'express';
import multer from 'multer';
import { z } from 'zod';
import { query } from '../db.js';
import { HttpError } from '../errors.js';
import { requireAuth } from '../middleware/auth.js';
import { validateBody } from '../middleware/validate.js';

/**
 * The user's own health profile: date of birth, gender, conditions and
 * allergies. Only the user can read or change it; admins only ever see
 * counts across all users (see /admin/analytics).
 */
export const profileRouter = Router();

const isoDate = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Use YYYY-MM-DD.');

const profileSchema = z.object({
  dateOfBirth: isoDate
    .refine((d) => d >= '1900-01-01' && d <= new Date().toISOString().slice(0, 10), {
      message: 'Enter a real date of birth.',
    })
    .nullish()
    .transform((v) => v ?? null),
  gender: z.enum(['female', 'male', 'unspecified']).nullish().transform((v) => v ?? null),
  conditions: z
    .array(z.string().trim().min(2, 'Too short.').max(60, 'Use 60 characters or fewer.'))
    .max(20, 'Up to 20 conditions.')
    .default([])
    // Same condition typed twice ("Asthma", "asthma") is kept once, as first typed.
    .transform((list) => list.filter((c, i) =>
      list.findIndex((x) => x.toLowerCase() === c.toLowerCase()) === i)),
  allergies: z.string().trim().max(255, 'Use 255 characters or fewer.').nullish()
    .transform((v) => v || null),
});

const toProfile = (u) => ({
  dateOfBirth: u.date_of_birth, // DATE comes back as "yyyy-MM-dd" (see db.js)
  gender: u.gender,
  conditions: u.conditions ?? [],
  allergies: u.allergies,
  updatedAt: u.profile_updated_at,
  // Shown on every device signed in to this account (Profile tab).
  displayName: u.display_name ?? null,
  // Changes whenever the photo changes, so a device knows to download it again.
  avatarUpdatedAt: u.avatar_updated_at ? new Date(u.avatar_updated_at).toISOString() : null,
});

const PROFILE_COLUMNS = `u.date_of_birth, u.gender, u.conditions, u.allergies, u.profile_updated_at,
       u.display_name, a.updated_at AS avatar_updated_at`;

async function readProfile(userId) {
  const { rows: [u] } = await query(
    `SELECT ${PROFILE_COLUMNS}
     FROM users u LEFT JOIN user_avatars a ON a.user_id = u.id
     WHERE u.id = $1`,
    [userId],
  );
  if (!u) throw new HttpError(401, 'Account not found.');
  return toProfile(u);
}

// GET /api/v1/me/profile
profileRouter.get('/me/profile', requireAuth, async (req, res) => {
  res.json({ profile: await readProfile(req.user.id) });
});

// PUT /api/v1/me/profile — the app sends the whole profile each time.
profileRouter.put('/me/profile', requireAuth, validateBody(profileSchema), async (req, res) => {
  const p = req.body;
  const { rowCount } = await query(
    `UPDATE users SET date_of_birth = $2, gender = $3, conditions = $4, allergies = $5,
            profile_updated_at = now()
     WHERE id = $1`,
    [req.user.id, p.dateOfBirth, p.gender, p.conditions, p.allergies],
  );
  if (!rowCount) throw new HttpError(401, 'Account not found.');
  res.json({ profile: await readProfile(req.user.id) });
});

// ---------------------------------------------------------------------------
// Display name and profile photo (Profile tab). The app keeps both on the
// phone first and uploads them when it is online.
// ---------------------------------------------------------------------------
const displayNameSchema = z.object({
  displayName: z
    .string()
    .transform((v) => v.trim().replace(/\s+/g, ' '))
    .pipe(z.string().max(40, 'Use 40 characters or fewer.'))
    .nullish()
    .transform((v) => v || null), // empty or null removes it
});

// PUT /api/v1/me/display-name  { displayName: "Aunty May" | null }
profileRouter.put('/me/display-name', requireAuth, validateBody(displayNameSchema), async (req, res) => {
  const { rowCount } = await query('UPDATE users SET display_name = $2 WHERE id = $1',
    [req.user.id, req.body.displayName]);
  if (!rowCount) throw new HttpError(401, 'Account not found.');
  res.json({ profile: await readProfile(req.user.id) });
});

const AVATAR_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp']);
const avatarUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 5 * 1024 * 1024, files: 1 },
  fileFilter: (req, file, cb) =>
    AVATAR_TYPES.has(file.mimetype)
      ? cb(null, true)
      : cb(new HttpError(415, 'Photo must be a JPEG, PNG or WebP image.')),
});

// PUT /api/v1/me/avatar — multipart field "photo"; replaces any earlier photo.
profileRouter.put('/me/avatar', requireAuth, avatarUpload.single('photo'), async (req, res) => {
  if (!req.file) throw new HttpError(422, 'Attach the image in a field called "photo".');
  await query(
    `INSERT INTO user_avatars (user_id, mime_type, data, updated_at)
     VALUES ($1, $2, $3, now())
     ON CONFLICT (user_id) DO UPDATE
       SET mime_type = EXCLUDED.mime_type, data = EXCLUDED.data, updated_at = now()`,
    [req.user.id, req.file.mimetype, req.file.buffer],
  );
  res.json({ profile: await readProfile(req.user.id) });
});

// GET /api/v1/me/avatar — the user's own photo (needs login; never public).
profileRouter.get('/me/avatar', requireAuth, async (req, res) => {
  const { rows: [a] } = await query('SELECT mime_type, data FROM user_avatars WHERE user_id = $1',
    [req.user.id]);
  if (!a) throw new HttpError(404, 'No profile photo.');
  res.set('Cache-Control', 'private, no-cache');
  res.type(a.mime_type).send(a.data);
});

// DELETE /api/v1/me/avatar — removes the photo on every device.
profileRouter.delete('/me/avatar', requireAuth, async (req, res) => {
  await query('DELETE FROM user_avatars WHERE user_id = $1', [req.user.id]);
  res.status(204).end();
});

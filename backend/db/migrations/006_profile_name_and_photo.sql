-- The display name and profile photo the user picks in the app's Profile tab,
-- so they show on every phone or tablet signed in to the same account.
-- Safe to run more than once.
ALTER TABLE users ADD COLUMN IF NOT EXISTS display_name VARCHAR(40);

-- One photo per user, stored in the database (Render's disk is wiped on
-- restart). Only the user can read it, through GET /me/avatar.
CREATE TABLE IF NOT EXISTS user_avatars (
    user_id    UUID        PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    mime_type  VARCHAR(20) NOT NULL,           -- image/jpeg, image/png, image/webp
    data       BYTEA       NOT NULL,           -- the image itself (≤ 5 MB)
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

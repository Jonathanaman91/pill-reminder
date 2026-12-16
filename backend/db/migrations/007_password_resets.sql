-- "Forgot password": one row per reset request. The email holds a link
-- (long random token) and a 6-digit code typed in the app. Only SHA-256
-- hashes are stored, so a leaked database cannot be used to reset anyone.
-- A row works once, for 30 minutes, and the code allows 5 wrong tries.
-- Safe to run more than once.
CREATE TABLE IF NOT EXISTS password_resets (
    id          UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash  CHAR(64)    NOT NULL UNIQUE,   -- the link in the email
    code_hash   CHAR(64)    NOT NULL,          -- the 6-digit code in the email
    attempts    SMALLINT    NOT NULL DEFAULT 0,
    expires_at  TIMESTAMPTZ NOT NULL,
    used_at     TIMESTAMPTZ,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_password_resets_user ON password_resets(user_id);

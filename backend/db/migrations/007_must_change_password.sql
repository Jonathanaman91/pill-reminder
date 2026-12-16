-- "Forgot password" without email: an admin gives the user a temporary
-- password from the Web Admin panel. This flag makes the app ask for a new
-- password right after the user logs in with it. Safe to run more than once.
ALTER TABLE users ADD COLUMN IF NOT EXISTS must_change_password BOOLEAN NOT NULL DEFAULT false;

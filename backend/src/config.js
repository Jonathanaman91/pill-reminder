import 'dotenv/config';

function required(name) {
  const value = process.env[name];
  if (!value) throw new Error(`Missing environment variable ${name}. See .env.example.`);
  return value;
}

export const config = {
  port: Number(process.env.PORT ?? 3000),
  databaseUrl: required('DATABASE_URL'),
  jwtAccessSecret: required('JWT_ACCESS_SECRET'),
  accessTokenTtl: process.env.ACCESS_TOKEN_TTL ?? '15m',
  refreshTokenTtlDays: Number(process.env.REFRESH_TOKEN_TTL_DAYS ?? 30),
  // "Forgot password" emails go through Brevo's HTTPS API, because Render's
  // free plan blocks the normal email (SMTP) ports. Without a key the server
  // still works, but no email leaves.
  brevoApiKey: process.env.BREVO_API_KEY ?? '',
  mailFrom: process.env.MAIL_FROM ?? '',
  mailFromName: process.env.MAIL_FROM_NAME ?? 'Pill Reminder',
  // Public address of this server, used to build the reset link in the email,
  // e.g. https://pill-reminder-api.onrender.com. Taken from the request if unset.
  publicBaseUrl: (process.env.PUBLIC_BASE_URL ?? '').replace(/\/+$/, ''),
  // Local testing only: print reset links in the server log instead of
  // emailing them. Never turn this on for the live server.
  logResetLinks: process.env.LOG_RESET_LINKS === 'true',
  corsOrigins: (process.env.CORS_ORIGINS ?? '').split(',').map((s) => s.trim()).filter(Boolean),
};

import { config } from '../config.js';

const BREVO_URL = 'https://api.brevo.com/v3/smtp/email';

/** True when the server has what it needs to send email. */
export const mailConfigured = () => Boolean(config.brevoApiKey && config.mailFrom);

/**
 * Sends one email through Brevo's HTTPS API (Render's free plan blocks the
 * usual SMTP ports, so plain SMTP would time out). Throws if Brevo refuses.
 */
export async function sendMail({ to, subject, text, html }) {
  if (!mailConfigured()) throw new Error('Email is not set up (BREVO_API_KEY / MAIL_FROM).');
  const res = await fetch(BREVO_URL, {
    method: 'POST',
    headers: {
      'api-key': config.brevoApiKey,
      'content-type': 'application/json',
      accept: 'application/json',
    },
    body: JSON.stringify({
      sender: { name: config.mailFromName, email: config.mailFrom },
      to: [{ email: to }],
      subject,
      textContent: text,
      htmlContent: html,
    }),
    signal: AbortSignal.timeout(10_000),
  });
  if (!res.ok) {
    // Brevo's reply explains the problem (bad key, unverified sender…);
    // it never contains the key itself.
    throw new Error(`Brevo answered ${res.status}: ${(await res.text()).slice(0, 300)}`);
  }
}

const escapeHtml = (s) =>
  String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

/** The "reset your password" email: a link for the browser and a code for the app. */
export function resetEmail({ name, link, code, minutes }) {
  const text = [
    `Hi ${name},`,
    '',
    'Someone asked to reset the password of your Pill Reminder account.',
    '',
    `In the app, enter this code: ${code}`,
    `Or open this link to choose a new password: ${link}`,
    '',
    `The code and link work once and stop working after ${minutes} minutes.`,
    'If you did not ask for this, ignore this email. Your password stays the same.',
  ].join('\n');

  const html = `<!doctype html><html><body style="margin:0;background:#F2F7F5;font-family:Roboto,Arial,sans-serif;color:#10201B">
  <div style="max-width:480px;margin:0 auto;padding:24px">
    <div style="background:#0B7A5E;color:#fff;border-radius:16px;padding:20px 24px;font-size:20px;font-weight:700">Pill Reminder</div>
    <div style="background:#fff;border-radius:16px;padding:24px;margin-top:16px">
      <p style="margin:0 0 12px">Hi ${escapeHtml(name)},</p>
      <p style="margin:0 0 16px">Someone asked to reset the password of your Pill Reminder account.</p>
      <p style="margin:0 0 8px">In the app, enter this code:</p>
      <p style="margin:0 0 20px;font-size:28px;font-weight:700;letter-spacing:6px;font-variant-numeric:tabular-nums">${code}</p>
      <p style="margin:0 0 20px">Or choose a new password in your browser:</p>
      <p style="margin:0 0 20px"><a href="${escapeHtml(link)}" style="display:inline-block;background:#0B7A5E;color:#fff;text-decoration:none;border-radius:12px;padding:12px 20px;font-weight:600">Reset password</a></p>
      <p style="margin:0;color:#4B5E58;font-size:14px">The code and link work once and stop working after ${minutes} minutes. If you did not ask for this, ignore this email. Your password stays the same.</p>
    </div>
  </div></body></html>`;

  return { subject: 'Reset your Pill Reminder password', text, html };
}

// Firebase is the password authority for accounts created by the mobile signup flow.
// Checking it on every login keeps email password resets consistent with MySQL.
async function verifyPassword(email, password) {
  const key = process.env.FIREBASE_WEB_API_KEY || 'AIzaSyB4o6eR7RxS5oCeXD3PNif2ycK0BNLCQjk';
  if (!key) {
    const error = new Error('Firebase authentication is not configured');
    error.status = 503;
    throw error;
  }
  const response = await fetch(`https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${encodeURIComponent(key)}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password, returnSecureToken: true }),
    signal: AbortSignal.timeout(15000),
  });
  const data = await response.json();
  if (!response.ok) {
    const error = new Error('Invalid email or password');
    const code = String(data.error?.message || '').split(' : ')[0];
    error.status = code === 'USER_DISABLED' ? 403
      : ['INVALID_LOGIN_CREDENTIALS','EMAIL_NOT_FOUND','INVALID_PASSWORD'].includes(code) ? 401
      : code === 'TOO_MANY_ATTEMPTS_TRY_LATER' ? 429 : 503;
    throw error;
  }
  return data;
}
module.exports = { verifyPassword };

import process from 'node:process';
const fixtureId = (n) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;

export async function signedIn(browser, subject, hash) {
  const context = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const token = JSON.parse(process.env.LDC_A7_SESSIONS)[subject];
  const user = { id: fixtureId(subject), email: `fixture${subject}@estin.dz`, email_confirmed_at: '2020-01-01T00:00:00Z' };
  await context.addInitScript(({ token, user }) => {
    if (location.hostname !== '127.0.0.1' || localStorage.getItem('ldc-browser-fixture-started')) return;
    localStorage.setItem('ldc-browser-fixture-started', '1');
    localStorage.setItem('ldc-auth-session', JSON.stringify({
      access_token: token, refresh_token: 'browser-fixture-refresh', token_type: 'bearer',
      expires_at: Math.floor(Date.now() / 1000) + 260, expires_in: 260, user,
    }));
  }, { token, user });
  // Auth is the only intercepted provider. Every business request reaches FastAPI.
  await context.route('https://auth.fixture.invalid/auth/v1/**', async (route) => {
    const headers = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
    await (route.request().method() === 'OPTIONS'
      ? route.fulfill({ status: 204, headers })
      : route.fulfill({ json: user, headers }));
  });
  const page = await context.newPage();
  await page.goto(`/#${hash}`);
  return { context, page };
}

import { spawn } from 'node:child_process';
import { once } from 'node:events';
import process from 'node:process';
import { setTimeout as delay } from 'node:timers/promises';

const port = Number(process.env.LDC_A7_FRONTEND_PORT || 4178);
const origin = `http://127.0.0.1:${port}`;
const apiUrl = process.env.LDC_A7_LIVE_API || '';
if (apiUrl) {
  const endpoint = new URL(apiUrl);
  if (endpoint.protocol !== 'http:' || endpoint.hostname !== '127.0.0.1' || endpoint.origin !== apiUrl) {
    throw new Error('Live fixture tests require a loopback API origin');
  }
}
const env = {
  ...process.env,
  VITE_SUPABASE_URL: 'https://auth.fixture.invalid',
  VITE_SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_fixture',
  VITE_IDENTITY_API_URL: apiUrl,
  LDC_A7_EXTERNAL_VITE: '1',
};

const vite = spawn(process.execPath, ['node_modules/vite/bin/vite.js', '--host', '127.0.0.1', '--port', String(port), '--strictPort'], {
  env, stdio: 'inherit', windowsHide: true,
});
const exited = once(vite, 'exit');
let browser;

async function ready() {
  const deadline = Date.now() + 45_000;
  while (Date.now() < deadline && vite.exitCode === null) {
    try {
      if ((await fetch(origin, { signal: AbortSignal.timeout(1000) })).ok) return;
    } catch (error) {
      if (error.name !== 'TimeoutError' && !(error instanceof TypeError)) throw error;
    }
    await delay(125);
  }
  throw new Error('The test-owned Vite server did not start');
}

try {
  await ready();
  browser = spawn(process.execPath, ['node_modules/playwright/cli.js', 'test', ...process.argv.slice(2)], {
    env, stdio: 'inherit', windowsHide: true,
  });
  const [code] = await once(browser, 'exit');
  process.exitCode = code ?? 1;
} finally {
  if (vite.exitCode === null) vite.kill();
  await exited;
}

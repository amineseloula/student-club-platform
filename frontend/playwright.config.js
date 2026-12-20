import process from 'node:process';
import { defineConfig } from '@playwright/test';

const port = Number(process.env.LDC_A7_FRONTEND_PORT || 4178);
const origin = `http://127.0.0.1:${port}`;
const liveApi = process.env.LDC_A7_LIVE_API || '';

export default defineConfig({
  testDir: './tests',
  outputDir: liveApi ? '../.cache/013a7-live-browser' : '../.cache/013a-browser-results',
  fullyParallel: true,
  workers: 2,
  use: { baseURL: origin, channel: process.env.LDC_BROWSER_CHANNEL || 'chrome' },
  webServer: process.env.LDC_A7_EXTERNAL_VITE ? undefined : {
    command: `node node_modules/vite/bin/vite.js --host 127.0.0.1 --port ${port} --strictPort`,
    url: origin,
    reuseExistingServer: false,
    env: { VITE_SUPABASE_URL: 'https://auth.fixture.invalid', VITE_SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_fixture', VITE_IDENTITY_API_URL: liveApi },
  },
});

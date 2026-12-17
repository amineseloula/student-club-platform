import process from 'node:process';
import { defineConfig } from '@playwright/test';

const origin = 'http://127.0.0.1:4178';

export default defineConfig({
  testDir: './tests',
  outputDir: '../.cache/013a-browser-results',
  fullyParallel: true,
  workers: 2,
  use: { baseURL: origin, channel: process.env.LDC_BROWSER_CHANNEL || 'chrome' },
  webServer: {
    command: 'node node_modules/vite/bin/vite.js --host 127.0.0.1 --port 4178 --strictPort',
    url: origin,
    reuseExistingServer: false,
    env: { VITE_SUPABASE_URL: 'https://auth.fixture.invalid', VITE_SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_fixture', VITE_IDENTITY_API_URL: '' },
  },
});

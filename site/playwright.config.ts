import { defineConfig, devices } from '@playwright/test'

const base = process.env.BASE ?? '/'

export default defineConfig({
  testDir: 'e2e',
  fullyParallel: true,
  use: { baseURL: `http://localhost:4173${base}` },
  projects: [
    { name: 'chromium', use: { ...devices['Desktop Chrome'], locale: 'en-US' } },
    { name: 'firefox', use: { ...devices['Desktop Firefox'], locale: 'en-US' } },
    { name: 'webkit', use: { ...devices['Desktop Safari'], locale: 'en-US' } },
    { name: 'iphone', use: { ...devices['iPhone 15'], locale: 'en-US' } },
  ],
  webServer: { command: 'npm run preview -- --port 4173 --strictPort', url: `http://localhost:4173${base}`, reuseExistingServer: false },
})

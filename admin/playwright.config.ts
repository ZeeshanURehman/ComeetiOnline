import { defineConfig, devices } from "@playwright/test";

// End-to-end tests against a local Supabase stack (`supabase start`) and the
// built dashboard. CI sets NEXT_PUBLIC_SUPABASE_* and SUPABASE_SERVICE_ROLE_KEY
// from `supabase status`. The service key is used only by the test setup to
// create staff accounts; the dashboard never sees it.
export default defineConfig({
  testDir: "./e2e",
  fullyParallel: false,
  workers: 1,
  retries: process.env.CI ? 1 : 0,
  reporter: process.env.CI ? [["github"], ["html", { open: "never" }]] : "list",
  use: {
    baseURL: "http://localhost:3100",
    trace: "retain-on-failure",
  },
  projects: [{ name: "chromium", use: { ...devices["Desktop Chrome"] } }],
  webServer: {
    command: "npx next start -p 3100",
    url: "http://localhost:3100/login",
    reuseExistingServer: !process.env.CI,
    timeout: 120_000,
  },
});

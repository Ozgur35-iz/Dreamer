import { defineConfig } from "@playwright/test";

const host = "127.0.0.1";
const localAuth = process.env.DREAMER_AUTH_E2E === "1";
const port = localAuth ? 3000 : 3100;
const baseURL = `http://${host}:${port}`;

export default defineConfig({
  testDir: "./tests/e2e",
  outputDir: "./test-results",
  reporter: [["list"], ["html", { open: "never" }]],
  use: {
    baseURL,
    browserName: "chromium",
    screenshot: localAuth ? "off" : "only-on-failure",
  },
  webServer: {
    command: `npm run dev -- --hostname ${host} --port ${port}`,
    url: baseURL,
    reuseExistingServer: false,
  },
});

import { expect, test } from "@playwright/test";

test("the Dreamer homepage loads and displays its heading", async ({
  page,
}) => {
  const response = await page.goto("/");

  expect(response?.ok()).toBe(true);
  await expect(
    page.getByRole("heading", { level: 1, name: "Dreamer", exact: true }),
  ).toBeVisible();
});

test("the dashboard redirects a visitor without a session to sign-in", async ({
  page,
}) => {
  await page.goto("/dashboard");

  await expect(page).toHaveURL("/auth/sign-in");
  await expect(
    page.getByRole("heading", { name: "Sign in", exact: true }),
  ).toBeVisible();
});

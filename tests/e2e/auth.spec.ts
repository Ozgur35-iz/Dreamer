import { randomUUID } from "node:crypto";
import {
  expect,
  test,
  type APIRequestContext,
  type Page,
} from "@playwright/test";

const enabled = process.env.DREAMER_AUTH_E2E === "1";
const supabase = "http://127.0.0.1:55421";
const mailpit = "http://127.0.0.1:55424";
const app = "http://127.0.0.1:3000";
const sessionCookieName = `sb-${new URL(supabase).hostname.split(".")[0]}-auth-token`;

test.skip(!enabled, "Requires the local Supabase and Mailpit integration run");

test.beforeAll(() => {
  if (
    process.env.NEXT_PUBLIC_SUPABASE_URL !== supabase ||
    !process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY?.startsWith(
      "sb_publishable_",
    )
  ) {
    throw new Error(
      "Use the local Supabase URL and publishable key for these tests.",
    );
  }
});

async function openMailLink(
  page: Page,
  request: APIRequestContext,
  email: string,
  subject: string,
  path: string,
) {
  let messageId: string | undefined;
  await expect
    .poll(
      async () => {
        const response = await request.get(`${mailpit}/api/v1/search`, {
          params: { query: `to:${email}` },
        });
        if (!response.ok()) return false;

        const { messages } = (await response.json()) as {
          messages: { ID: string; Subject: string }[];
        };
        messageId = messages.find((message) => message.Subject === subject)?.ID;
        return Boolean(messageId);
      },
      { timeout: 15_000, message: `Mailpit received ${subject}` },
    )
    .toBe(true);

  const response = await request.get(`${mailpit}/api/v1/message/${messageId}`);
  expect(response.ok(), "Mailpit returned the requested email").toBe(true);
  const { HTML } = (await response.json()) as { HTML: string };
  const href = HTML.match(/href="([^"]+)"/i)?.[1];
  const prefix = `${app}${path}#token_hash=`;
  if (!href?.startsWith(prefix))
    throw new Error("Email link points to an unexpected destination.");

  await openLink(page, path, href.slice(prefix.length));
  return href.slice(prefix.length);
}

async function openLink(page: Page, path: string, tokenHash: string) {
  await page.goto("/");
  const url = new URL(path, app);
  url.hash = new URLSearchParams({ token_hash: tokenHash }).toString();

  try {
    await page.goto(url.href);
    await page.waitForURL(
      (current) => current.pathname === path && current.hash === "",
      { timeout: 5_000 },
    );
  } catch {
    throw new Error(
      "The authentication form did not load and clear its email link.",
    );
  }
}

async function enterCredentials(page: Page, email: string, password: string) {
  await page.getByLabel("Email address").fill(email);
  await page.getByLabel("Password", { exact: true }).fill(password);
}

async function enterResetPassword(page: Page, password: string) {
  await page.getByLabel("New password", { exact: true }).fill(password);
  await page.getByLabel("Confirm new password").fill(password);
  await page.getByRole("button", { name: "Set new password" }).click();
}

function rejectedSessionCookie(expiresIn: number) {
  const expiresAt = Math.floor(Date.now() / 1000) + expiresIn;
  const subject = randomUUID();
  const header = Buffer.from(
    JSON.stringify({ alg: "HS256", typ: "JWT" }),
  ).toString("base64url");
  const claims = Buffer.from(
    JSON.stringify({ sub: subject, exp: expiresAt }),
  ).toString("base64url");
  const session = {
    access_token: `${header}.${claims}.aW52YWxpZC1zaWduYXR1cmU`,
    refresh_token: randomUUID(),
    expires_at: expiresAt,
    user: { id: subject },
  };

  return `base64-${Buffer.from(JSON.stringify(session)).toString("base64url")}`;
}

for (const [label, cookieValue] of [
  ["a malformed session cookie", () => "malformed-session-cookie"],
  ["a session with an invalid signature", () => rejectedSessionCookie(3_600)],
  [
    "an expired session with an invalid refresh token",
    () => rejectedSessionCookie(-60),
  ],
] as const) {
  test(`the dashboard rejects ${label}`, async ({ context, page }) => {
    await context.addCookies([
      { name: sessionCookieName, value: cookieValue(), url: app },
    ]);

    await page.goto("/dashboard");

    await expect(page).toHaveURL("/auth/sign-in");
    await expect(
      page.getByRole("heading", { name: "Sign in", exact: true }),
    ).toBeVisible();
  });
}

test("uses local Auth and Mailpit for email confirmation and password recovery", async ({
  page,
  request,
  context,
}) => {
  test.setTimeout(90_000);

  const email = `dreamer-auth-${randomUUID()}@example.com`;
  const unknownEmail = `dreamer-auth-${randomUUID()}@example.com`;
  const originalPassword = randomUUID();
  const replacementPassword = randomUUID();
  const authHeaders = {
    apikey: process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
    "x-supabase-api-version": "2024-01-01",
  };
  const main = page.getByRole("main");
  const formError = main.getByRole("alert");
  const formStatus = main.getByRole("status");

  const shortPasswordResponse = await request.post(
    `${supabase}/auth/v1/signup`,
    {
      headers: authHeaders,
      data: { email, password: randomUUID().slice(0, 11) },
    },
  );
  const { code } = (await shortPasswordResponse.json()) as { code?: string };
  expect(
    code === "weak_password",
    "Supabase rejects an 11-character password",
  ).toBe(true);

  await page.goto("/auth/sign-up");
  await enterCredentials(page, email, originalPassword);
  await page.getByRole("button", { name: "Create account" }).click();
  const signUpMessage =
    "If this address can be registered, we’ll send a confirmation email.";
  await expect(formStatus).toHaveText(signUpMessage);

  await page.goto("/auth/sign-in");
  await enterCredentials(page, email, originalPassword);
  await page.getByRole("button", { name: "Sign in" }).click();
  const signInError = "Unable to sign in with those credentials.";
  await expect(formError).toHaveText(signInError);

  const confirmation = await openMailLink(
    page,
    request,
    email,
    "Confirm your Dreamer email",
    "/auth/confirm",
  );
  await page.getByRole("button", { name: "Confirm email" }).click();
  await expect(formStatus).toHaveText(
    "Your email is confirmed. You can now sign in.",
  );
  expect(
    (await context.cookies(app)).some(({ name }) => name.startsWith("sb-")),
  ).toBe(false);

  await openLink(page, "/auth/confirm", confirmation);
  await page.getByRole("button", { name: "Confirm email" }).click();
  await expect(formError).toHaveText(
    "This link is invalid, expired, or already used. Return to sign-up to try again.",
  );

  const duplicate = await request.post(`${supabase}/auth/v1/signup`, {
    headers: authHeaders,
    data: { email, password: originalPassword },
  });
  const duplicateBody = (await duplicate.json()) as {
    access_token?: string;
    code?: string;
  };
  expect(
    duplicate.ok() && !duplicateBody.access_token && !duplicateBody.code,
    "Supabase obfuscates a confirmed duplicate signup without a session",
  ).toBe(true);

  await page.goto("/auth/sign-up");
  await enterCredentials(page, email, originalPassword);
  await page.getByRole("button", { name: "Create account" }).click();
  await expect(formStatus).toHaveText(signUpMessage);

  await page.goto("/auth/sign-in");
  await enterCredentials(page, unknownEmail, originalPassword);
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(formError).toHaveText(signInError);
  await enterCredentials(page, email, originalPassword);
  await page.getByRole("button", { name: "Sign in" }).click();
  const dashboardHeading = page.getByRole("heading", {
    name: "Dashboard",
    exact: true,
  });
  await expect(page).toHaveURL("/dashboard");
  await expect(dashboardHeading).toBeVisible();

  await page.reload();
  await expect(dashboardHeading).toBeVisible();
  await page.getByRole("link", { name: "Dreamer", exact: true }).click();
  await expect(page).toHaveURL("/");
  await page.getByRole("link", { name: "Sign in", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "You’re signed in" }),
  ).toBeVisible();

  await page.goto("/dashboard");
  await expect(dashboardHeading).toBeVisible();
  await page.getByRole("button", { name: "Sign out" }).click();
  await expect(page).toHaveURL("/auth/sign-in");
  await page.goto("/dashboard");
  await expect(page).toHaveURL("/auth/sign-in");
  await expect(
    page.getByRole("heading", { name: "Sign in", exact: true }),
  ).toBeVisible();

  const recoveryMessage =
    "If an account exists for this address, we’ll send a password reset email.";
  for (const address of [email, unknownEmail]) {
    await page.goto("/auth/forgot-password");
    await page.getByLabel("Email address").fill(address);
    await page.getByRole("button", { name: "Send reset link" }).click();
    await expect(formStatus).toHaveText(recoveryMessage);
  }

  await openLink(page, "/auth/reset-password", "invalid-recovery-link");
  await enterResetPassword(page, replacementPassword);
  await expect(formError).toHaveText(
    "This link is invalid, expired, or already used. Request a new reset link.",
  );

  const recovery = await openMailLink(
    page,
    request,
    email,
    "Reset your Dreamer password",
    "/auth/reset-password",
  );
  await enterResetPassword(page, replacementPassword);
  await expect(formStatus).toHaveText(
    "Your password was updated. Sign in with your new password.",
  );
  expect(
    (await context.cookies(app)).some(({ name }) => name.startsWith("sb-")),
  ).toBe(false);

  await openLink(page, "/auth/reset-password", recovery);
  await enterResetPassword(page, originalPassword);
  await expect(formError).toHaveText(
    "This link is invalid, expired, or already used. Request a new reset link.",
  );

  await page.goto("/auth/sign-in");
  await enterCredentials(page, email, originalPassword);
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(formError).toHaveText(signInError);
  await enterCredentials(page, email, replacementPassword);
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(page).toHaveURL("/dashboard");
  await expect(dashboardHeading).toBeVisible();
  await page.getByRole("button", { name: "Sign out" }).click();
  await expect(
    page.getByRole("heading", { name: "Sign in", exact: true }),
  ).toBeVisible();
});

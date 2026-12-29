import { afterEach, beforeEach, expect, test, vi } from "vitest";
import {
  confirmEmail,
  requestPasswordReset,
  resetPassword,
  signIn,
  signOut,
  signUp,
} from "../../src/app/auth/actions";

const sdk = vi.hoisted(() => ({
  temporary: vi.fn(),
  browserSession: vi.fn(),
  cookies: vi.fn(),
  redirect: vi.fn((path: string) => {
    throw new Error(`Redirect to ${path}`);
  }),
}));

vi.mock("@supabase/supabase-js", () => ({ createClient: sdk.temporary }));
vi.mock("@supabase/ssr", () => ({ createServerClient: sdk.browserSession }));
vi.mock("next/headers", () => ({ cookies: sdk.cookies }));
vi.mock("next/navigation", () => ({ redirect: sdk.redirect }));

const email = "learner@example.com";
const password = "synthetic-password";
const tokenHash = "synthetic-token-hash";
const session = { data: { session: {} }, error: null };

function formData(fields: Record<string, string>) {
  const data = new FormData();
  for (const [key, value] of Object.entries(fields)) data.set(key, value);
  return data;
}

function temporaryAuth() {
  const auth = {
    signUp: vi.fn().mockResolvedValue({ error: null }),
    resetPasswordForEmail: vi.fn().mockResolvedValue({ error: null }),
    verifyOtp: vi.fn().mockResolvedValue(session),
    updateUser: vi.fn().mockResolvedValue({ error: null }),
    signOut: vi.fn().mockResolvedValue({ error: null }),
  };
  sdk.temporary.mockReturnValue({ auth });
  return auth;
}

beforeEach(() => {
  vi.clearAllMocks();
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", "https://dreamer-test.supabase.co");
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", "sb_publishable_test-key");
});

afterEach(() => vi.unstubAllEnvs());

test("validates email, password length, and confirmation before contacting Supabase", async () => {
  expect(
    await signUp({}, formData({ email: "bad-email", password })),
  ).toHaveProperty("error", "Enter a valid email address.");
  expect(
    await signUp({}, formData({ email, password: "😀".repeat(11) })),
  ).toHaveProperty("error", "Use at least 12 characters for your password.");
  expect(await signIn({}, formData({ email }))).toHaveProperty(
    "error",
    "Enter your password.",
  );
  expect(
    await resetPassword(
      {},
      formData({ tokenHash, password, confirmPassword: `${password}x` }),
    ),
  ).toHaveProperty("error", "Enter the same password in both fields.");
  expect(
    await resetPassword({}, formData({ password, confirmPassword: password })),
  ).toHaveProperty("error", "This link is invalid, expired, or already used.");
  expect(sdk.temporary).not.toHaveBeenCalled();
  expect(sdk.browserSession).not.toHaveBeenCalled();
});

test("email requests return identical responses after success or account-related errors", async () => {
  const auth = temporaryAuth();
  const signup = formData({ email, password: "a".repeat(12) });
  const recovery = formData({ email });

  const signedUp = await signUp({}, signup);
  auth.signUp.mockResolvedValueOnce({
    error: { message: "User already registered" },
  });
  expect(await signUp({}, signup)).toEqual(signedUp);

  const recovered = await requestPasswordReset({}, recovery);
  auth.resetPasswordForEmail.mockRejectedValueOnce(new Error("User not found"));
  expect(await requestPasswordReset({}, recovery)).toEqual(recovered);
  expect(auth.signOut).toHaveBeenCalledTimes(4);
  expect(sdk.cookies).not.toHaveBeenCalled();
});

test("sign-in masks Auth errors and normal sign-out uses local scope", async () => {
  const auth = {
    signInWithPassword: vi.fn(),
    signOut: vi.fn().mockResolvedValue({ error: null }),
  };
  sdk.browserSession.mockReturnValue({ auth });
  const data = formData({ email, password: "legacy" });

  for (const code of ["email_not_confirmed", "invalid_credentials"]) {
    auth.signInWithPassword.mockResolvedValueOnce({ error: { code } });
    expect(await signIn({}, data)).toEqual({
      error: "Unable to sign in with those credentials.",
    });
  }

  auth.signInWithPassword.mockResolvedValueOnce(session);
  await expect(signIn({}, data)).rejects.toThrow("Redirect to /auth/sign-in");
  await expect(signOut()).rejects.toThrow("Redirect to /auth/sign-in");
  expect(auth.signOut).toHaveBeenCalledWith({ scope: "local" });
  expect(sdk.temporary).not.toHaveBeenCalled();
});

test("email confirmation creates no browser session and revokes the temporary session", async () => {
  const auth = temporaryAuth();

  await expect(confirmEmail({}, formData({ tokenHash }))).rejects.toThrow(
    "Redirect to /auth/sign-in?status=confirmed",
  );

  expect(sdk.temporary).toHaveBeenCalledWith(
    expect.any(String),
    expect.any(String),
    {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false,
      },
    },
  );
  expect(auth.verifyOtp).toHaveBeenCalledWith({
    token_hash: tokenHash,
    type: "signup",
  });
  expect(auth.signOut).toHaveBeenCalledWith({ scope: "local" });
  expect(sdk.cookies).not.toHaveBeenCalled();
});

test("invalid, expired, or used links cannot update passwords through an existing browser session", async () => {
  const auth = temporaryAuth();
  const updateUser = vi.fn();
  sdk.browserSession.mockReturnValue({ auth: { updateUser } });
  const data = formData({ tokenHash, password, confirmPassword: password });

  for (const code of ["validation_failed", "otp_expired", "otp_disabled"]) {
    const rejectedVerification = { data: { session: null }, error: { code } };
    auth.verifyOtp.mockResolvedValueOnce(rejectedVerification);
    expect((await resetPassword({}, data)).error).toContain(
      "invalid, expired, or already used",
    );
    auth.verifyOtp.mockResolvedValueOnce(rejectedVerification);
    expect((await confirmEmail({}, data)).error).toContain(
      "invalid, expired, or already used",
    );
  }

  expect(auth.updateUser).not.toHaveBeenCalled();
  expect(updateUser).not.toHaveBeenCalled();
  expect(sdk.browserSession).not.toHaveBeenCalled();
  expect(auth.signOut).toHaveBeenCalledTimes(6);
});

test("recovery verifies before updating and cleans up even when updating throws", async () => {
  const auth = temporaryAuth();
  const data = formData({ tokenHash, password, confirmPassword: password });
  auth.updateUser.mockRejectedValueOnce(new Error("Transport failed"));

  expect((await resetPassword({}, data)).error).toContain(
    "Request a new reset link",
  );
  expect(auth.verifyOtp).toHaveBeenCalledWith({
    token_hash: tokenHash,
    type: "recovery",
  });
  expect(auth.verifyOtp).toHaveBeenCalledBefore(auth.updateUser);
  expect(auth.updateUser).toHaveBeenCalledBefore(auth.signOut);

  await expect(resetPassword({}, data)).rejects.toThrow(
    "Redirect to /auth/sign-in?status=reset",
  );
  expect(auth.signOut).toHaveBeenCalledTimes(2);
  expect(auth.signOut).toHaveBeenLastCalledWith({ scope: "local" });
  expect(sdk.cookies).not.toHaveBeenCalled();
});

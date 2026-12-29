import { renderToStaticMarkup } from "react-dom/server";
import { afterEach, beforeEach, expect, test, vi } from "vitest";
import Dashboard from "../../src/app/dashboard/page";

const auth = vi.hoisted(() => ({ getClaims: vi.fn() }));

vi.mock("../../src/lib/supabase/server", () => ({
  createClient: async () => ({ auth }),
}));
vi.mock("next/navigation", () => ({
  redirect(path: string) {
    throw new Error(`Redirect to ${path}`);
  },
}));

beforeEach(() => {
  auth.getClaims.mockReset();
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", "https://dreamer-test.supabase.co");
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", "sb_publishable_test-key");
});

afterEach(() => vi.unstubAllEnvs());

test("the dashboard renders for a verified subject", async () => {
  auth.getClaims.mockResolvedValue({
    data: { claims: { sub: "synthetic-learner" } },
    error: null,
  });

  const markup = renderToStaticMarkup(await Dashboard());

  expect(auth.getClaims).toHaveBeenCalledOnce();
  expect(markup).toContain("Dashboard");
  expect(markup).toContain("Sign out");
});

test.each([
  { data: null, error: null },
  { data: { claims: { sub: "" } }, error: null },
  { data: null, error: new Error("Invalid session") },
])(
  "the dashboard redirects without verified identity",
  async (claimsResult) => {
    auth.getClaims.mockResolvedValue(claimsResult);

    await expect(Dashboard()).rejects.toThrow("Redirect to /auth/sign-in");
    expect(auth.getClaims).toHaveBeenCalledOnce();
  },
);

test("the dashboard redirects when verification is unavailable", async () => {
  auth.getClaims.mockRejectedValue(new Error("Auth unavailable"));

  await expect(Dashboard()).rejects.toThrow("Redirect to /auth/sign-in");
});

test("the dashboard redirects without Supabase configuration", async () => {
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", undefined);
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", undefined);

  await expect(Dashboard()).rejects.toThrow("Redirect to /auth/sign-in");
  expect(auth.getClaims).not.toHaveBeenCalled();
});

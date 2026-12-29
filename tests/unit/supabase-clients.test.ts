import type { CookieMethodsServer } from "@supabase/ssr";
import { afterEach, beforeEach, expect, test, vi } from "vitest";
import { createClient as createBrowserClient } from "../../src/lib/supabase/client";
import { createClient as createServerClient } from "../../src/lib/supabase/server";

const sdk = vi.hoisted(() => ({
  browser: vi.fn(),
  server: vi.fn<
    (
      url: string,
      key: string,
      options: { cookies: CookieMethodsServer },
    ) => object
  >(() => ({})),
  cookies: vi.fn(),
}));

vi.mock("@supabase/ssr", () => ({
  createBrowserClient: sdk.browser,
  createServerClient: sdk.server,
}));
vi.mock("next/headers", () => ({ cookies: sdk.cookies }));

const hostedUrl = "https://dreamer-test.supabase.co";
const publishableKey = "sb_publishable_synthetic-test-key";

beforeEach(() => {
  vi.clearAllMocks();
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", hostedUrl);
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", publishableKey);
});

afterEach(() => vi.unstubAllEnvs());

test("uses the public project configuration in both factories", async () => {
  sdk.cookies.mockResolvedValue({});

  createBrowserClient();
  await createServerClient();

  expect(sdk.browser).toHaveBeenCalledWith(hostedUrl, publishableKey);
  expect(sdk.server).toHaveBeenCalledWith(hostedUrl, publishableKey, {
    cookies: { getAll: expect.any(Function), setAll: expect.any(Function) },
  });
});

test("accepts the local Supabase API URL", () => {
  const localUrl = "http://127.0.0.1:55421";
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", localUrl);

  createBrowserClient();

  expect(sdk.browser).toHaveBeenCalledWith(localUrl, publishableKey);
});

test.each([
  undefined,
  " ",
  "not a URL",
  "https://your-supabase-project.example",
  "http://dreamer-test.supabase.co",
  "https://user:pass@dreamer-test.supabase.co",
])("rejects an unusable project URL (%s)", async (url) => {
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", url);

  expect(createBrowserClient).toThrow("NEXT_PUBLIC_SUPABASE_URL");
  await expect(createServerClient()).rejects.toThrow(
    "NEXT_PUBLIC_SUPABASE_URL",
  );
  expect(sdk.browser).not.toHaveBeenCalled();
  expect(sdk.server).not.toHaveBeenCalled();
});

test.each([
  undefined,
  " ",
  "your-publishable-key",
  "sb_publishable_",
  "sb_secret_synthetic-test-key",
  "synthetic.legacy.service-role",
])("rejects an unusable key (%s)", async (key) => {
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", key);
  const message =
    /^NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY must be a Supabase publishable key\.$/;

  expect(createBrowserClient).toThrow(message);
  await expect(createServerClient()).rejects.toThrow(message);
  expect(sdk.browser).not.toHaveBeenCalled();
  expect(sdk.server).not.toHaveBeenCalled();
});

test("binds each server client to its own request cookies", async () => {
  const firstCookies = {
    getAll: () => [{ name: "session", value: "first" }],
    set: vi.fn(),
  };
  const secondCookies = {
    getAll: () => [{ name: "session", value: "second" }],
    set: vi.fn(),
  };
  sdk.cookies
    .mockResolvedValueOnce(firstCookies)
    .mockResolvedValueOnce(secondCookies);

  expect(await createServerClient()).not.toBe(await createServerClient());

  const firstAdapter = sdk.server.mock.calls[0][2].cookies;
  const secondAdapter = sdk.server.mock.calls[1][2].cookies;
  expect(firstAdapter.getAll()).toEqual(firstCookies.getAll());
  expect(secondAdapter.getAll()).toEqual(secondCookies.getAll());

  const options = { path: "/", maxAge: 60 };
  firstAdapter.setAll?.([{ name: "session", value: "updated", options }], {});
  expect(firstCookies.set).toHaveBeenCalledWith("session", "updated", options);
  expect(secondCookies.set).not.toHaveBeenCalled();
});

test("tolerates a read-only Server Component cookie store", async () => {
  const set = vi.fn().mockImplementation(() => {
    throw new Error(
      "Cookies can only be modified in a Server Action or Route Handler.",
    );
  });
  sdk.cookies.mockResolvedValue({ set });
  await createServerClient();

  const adapter = sdk.server.mock.calls[0][2].cookies;
  const cookies = [{ name: "session", value: "updated", options: {} }];
  expect(() => adapter.setAll?.(cookies, {})).not.toThrow();
  expect(set).toHaveBeenCalled();

  set.mockImplementation(() => {
    throw new Error("Unexpected write failure");
  });
  expect(() => adapter.setAll?.(cookies, {})).toThrow(
    "Unexpected write failure",
  );
});

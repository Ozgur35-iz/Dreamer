import "next/dist/server/node-environment-baseline";
import { unstable_doesMiddlewareMatch } from "next/experimental/testing/server";
import { NextRequest } from "next/server";
import { afterEach, beforeEach, expect, test, vi } from "vitest";
import { config, proxy } from "../../src/proxy";

const supabaseUrl = "https://dreamer-test.supabase.co";
const publishableKey = "sb_publishable_synthetic-test-key";
const cookieName = "sb-dreamer-test-auth-token";
const user = { id: "synthetic-learner", aud: "authenticated" };

function session(expiresAt: number, refreshToken: string) {
  // A synthetic token for the mocked Auth API's /user verification path.
  const header = Buffer.from(JSON.stringify({ alg: "HS256" })).toString(
    "base64url",
  );
  const payload = Buffer.from(
    JSON.stringify({ sub: user.id, exp: expiresAt }),
  ).toString("base64url");

  return {
    access_token: `${header}.${payload}.c3ludGhldGlj`,
    refresh_token: refreshToken,
    expires_at: expiresAt,
    expires_in: 3600,
    token_type: "bearer",
    user,
  };
}

function requestWithExpiredSession() {
  const expired = session(
    Math.floor(Date.now() / 1000) - 60,
    "old-refresh-token",
  );
  const cookie = `base64-${Buffer.from(JSON.stringify(expired)).toString("base64url")}`;
  const midpoint = Math.floor(cookie.length / 2);

  return new NextRequest("http://localhost:3100/", {
    headers: {
      cookie: `theme=light; ${cookieName}.0=${cookie.slice(0, midpoint)}; ${cookieName}.1=${cookie.slice(midpoint)}`,
    },
  });
}

beforeEach(() => {
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", supabaseUrl);
  vi.stubEnv("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", publishableKey);
});

afterEach(() => {
  vi.unstubAllEnvs();
  vi.unstubAllGlobals();
});

test("refreshes an expired session and forwards cookie changes and cache headers", async () => {
  const refreshed = session(
    Math.floor(Date.now() / 1000) + 3600,
    "rotated-refresh-token",
  );
  const authFetch = vi.fn(
    async (input: string | URL | Request, init?: RequestInit) => {
      const url = new URL(String(input));
      expect(url.origin).toBe(supabaseUrl);
      expect(new Headers(init?.headers).get("apikey")).toBe(publishableKey);

      if (url.pathname === "/auth/v1/token") {
        expect(url.searchParams.get("grant_type")).toBe("refresh_token");
        expect(JSON.parse(String(init?.body))).toEqual({
          refresh_token: "old-refresh-token",
        });
        return Response.json(refreshed);
      }

      expect(url.pathname).toBe("/auth/v1/user");
      expect(new Headers(init?.headers).get("authorization")).toBe(
        `Bearer ${refreshed.access_token}`,
      );
      return Response.json(user);
    },
  );
  vi.stubGlobal("fetch", authFetch);

  const response = await proxy(requestWithExpiredSession());

  expect(authFetch).toHaveBeenCalledTimes(2);
  const cookie = response.cookies.get(cookieName);
  expect(cookie).toMatchObject({ path: "/", sameSite: "lax" });
  expect(cookie?.value).toMatch(/^base64-/);
  expect(response.headers.get("x-middleware-request-cookie")).toBe(
    `theme=light; ${cookieName}=${cookie?.value}`,
  );
  expect(response.cookies.get(`${cookieName}.0`)?.maxAge).toBe(0);
  expect(response.cookies.get(`${cookieName}.1`)?.maxAge).toBe(0);
  expect(response.headers.get("cache-control")).toContain("no-store");
  expect(response.headers.get("expires")).toBe("0");
  expect(response.headers.get("pragma")).toBe("no-cache");

  const nextResponse = await proxy(
    new NextRequest("http://localhost:3100/", {
      headers: { cookie: `${cookieName}=${cookie?.value}` },
    }),
  );

  expect(authFetch).toHaveBeenCalledTimes(3);
  expect(nextResponse.cookies.getAll()).toEqual([]);
});

test("clears expired cookies when Supabase rejects the refresh and continues without redirecting", async () => {
  const authFetch = vi.fn(async () =>
    Response.json(
      { code: "refresh_token_not_found", message: "Refresh token not found" },
      { status: 400 },
    ),
  );
  vi.stubGlobal("fetch", authFetch);

  const response = await proxy(requestWithExpiredSession());

  expect(authFetch).toHaveBeenCalledOnce();
  expect(response.headers.get("location")).toBeNull();
  expect(response.headers.get("x-middleware-next")).toBe("1");
  expect(response.headers.get("x-middleware-request-cookie")).toBe(
    "theme=light",
  );
  expect(response.cookies.get(`${cookieName}.0`)?.maxAge).toBe(0);
  expect(response.cookies.get(`${cookieName}.1`)?.maxAge).toBe(0);
  expect(response.headers.get("cache-control")).toContain("no-store");
});

test.each([publishableKey, undefined, "invalid-key"])(
  "continues an anonymous request without contacting Supabase (key %s)",
  async (key) => {
    const authFetch = vi.fn();
    vi.stubGlobal("fetch", authFetch);
    vi.stubEnv("NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY", key);
    const request =
      key === publishableKey
        ? new NextRequest("http://localhost:3100/")
        : requestWithExpiredSession();

    const response = await proxy(request);

    expect(authFetch).not.toHaveBeenCalled();
    expect(response.headers.get("x-middleware-next")).toBe("1");
    expect(response.headers.get("location")).toBeNull();
    expect(response.cookies.getAll()).toEqual([]);
  },
);

test("matches application requests and skips static and image assets", () => {
  expect(unstable_doesMiddlewareMatch({ config, url: "/" })).toBe(true);
  expect(unstable_doesMiddlewareMatch({ config, url: "/learn" })).toBe(true);

  for (const url of [
    "/_next/static/chunk.js",
    "/_next/image",
    "/favicon.ico",
    "/cover.webp",
  ]) {
    expect(unstable_doesMiddlewareMatch({ config, url })).toBe(false);
  }
});

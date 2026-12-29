const urlVariable = "NEXT_PUBLIC_SUPABASE_URL";
const keyVariable = "NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY";

function isProjectUrl(value: string) {
  if (!/^https?:\/\/[^/]/i.test(value)) return false;

  try {
    const url = new URL(value);
    const loopbackHosts = ["localhost", "127.0.0.1", "[::1]"];

    return (
      (url.protocol === "https:" || loopbackHosts.includes(url.hostname)) &&
      url.hostname !== "your-supabase-project.example" &&
      !url.username &&
      !url.password &&
      !url.search &&
      !url.hash
    );
  } catch {
    return false;
  }
}

export function readSupabaseConfig() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL?.trim();
  const publishableKey =
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY?.trim();

  if (!url || !isProjectUrl(url)) {
    return {
      error: `${urlVariable} must be an HTTPS project URL or a local HTTP Supabase URL.`,
    };
  }

  if (
    !publishableKey ||
    !/^sb_publishable_[A-Za-z0-9_-]+$/.test(publishableKey)
  ) {
    return { error: `${keyVariable} must be a Supabase publishable key.` };
  }

  return { url, publishableKey };
}

export function requireSupabaseConfig() {
  const config = readSupabaseConfig();

  if (config.error !== undefined) throw new Error(config.error);

  return config;
}

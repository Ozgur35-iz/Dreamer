import { createServerClient } from "@supabase/ssr";
import {
  createClient as createSupabaseClient,
  type SupabaseClient,
} from "@supabase/supabase-js";
import { cookies } from "next/headers";
import { requireSupabaseConfig } from "./config";

export async function createClient() {
  const { url, publishableKey } = requireSupabaseConfig();
  const cookieStore = await cookies();

  return createServerClient(url, publishableKey, {
    cookies: {
      getAll() {
        return cookieStore.getAll();
      },
      setAll(cookiesToSet) {
        try {
          for (const { name, value, options } of cookiesToSet) {
            cookieStore.set(name, value, options);
          }
        } catch (error) {
          if (
            !(error instanceof Error) ||
            !error.message.startsWith(
              "Cookies can only be modified in a Server Action or Route Handler.",
            )
          ) {
            throw error;
          }
        }
      },
    },
  });
}

export async function withTemporaryAuth<T>(
  operation: (auth: SupabaseClient["auth"]) => Promise<T>,
) {
  const { url, publishableKey } = requireSupabaseConfig();
  const client = createSupabaseClient(url, publishableKey, {
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      detectSessionInUrl: false,
    },
  });

  try {
    return await operation(client.auth);
  } finally {
    try {
      await client.auth.signOut({ scope: "local" });
    } catch {
      // A transport failure can't expose the discarded in-memory session.
    }
  }
}

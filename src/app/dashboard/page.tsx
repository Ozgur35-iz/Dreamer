import Link from "next/link";
import { redirect } from "next/navigation";
import { readSupabaseConfig } from "../../lib/supabase/config";
import { createClient } from "../../lib/supabase/server";
import { SignOutForm } from "../auth/forms";

export const dynamic = "force-dynamic";

export default async function Dashboard() {
  if (readSupabaseConfig().error !== undefined) redirect("/auth/sign-in");

  let subject: string | undefined;
  try {
    const { auth } = await createClient();
    const { data, error } = await auth.getClaims();
    if (!error) subject = data?.claims.sub;
  } catch {
    // If identity cannot be verified, the dashboard stays unavailable.
  }

  if (typeof subject !== "string" || !subject.trim()) redirect("/auth/sign-in");

  return (
    <main className="mx-auto max-w-md space-y-6 px-6 py-12">
      <Link href="/" className="underline">
        Dreamer
      </Link>
      <h1 className="text-3xl font-semibold">Dashboard</h1>
      <SignOutForm />
    </main>
  );
}

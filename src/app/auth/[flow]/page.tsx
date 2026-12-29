import Link from "next/link";
import { notFound } from "next/navigation";
import type { AuthFlow } from "../../../lib/auth/validation";
import { readSupabaseConfig } from "../../../lib/supabase/config";
import { createClient } from "../../../lib/supabase/server";
import { AuthForm, SignOutForm } from "../forms";

const pages: Record<
  AuthFlow,
  { title: string; links: { flow: AuthFlow; label: string }[] }
> = {
  "sign-up": {
    title: "Create your account",
    links: [{ flow: "sign-in", label: "Sign in" }],
  },
  "sign-in": {
    title: "Sign in",
    links: [
      { flow: "sign-up", label: "Create an account" },
      { flow: "forgot-password", label: "Forgot your password?" },
    ],
  },
  "forgot-password": {
    title: "Reset your password",
    links: [{ flow: "sign-in", label: "Back to sign-in" }],
  },
  confirm: {
    title: "Confirm your email",
    links: [{ flow: "sign-up", label: "Back to sign-up" }],
  },
  "reset-password": {
    title: "Set a new password",
    links: [{ flow: "forgot-password", label: "Request a new reset link" }],
  },
};

export default async function AuthPage({
  params,
  searchParams,
}: PageProps<"/auth/[flow]">) {
  const { flow } = await params;
  if (!Object.hasOwn(pages, flow)) notFound();

  const authFlow = flow as AuthFlow;
  const page = pages[authFlow];
  let signedIn = false;
  let message: string | undefined;

  if (authFlow === "sign-in") {
    const { status } = await searchParams;
    if (status === "confirmed")
      message = "Your email is confirmed. You can now sign in.";
    if (status === "reset")
      message = "Your password was updated. Sign in with your new password.";

    if (readSupabaseConfig().error === undefined) {
      const { auth } = await createClient();
      const { data } = await auth.getClaims();
      signedIn = Boolean(data?.claims.sub);
    }
  }

  return (
    <main className="mx-auto max-w-md space-y-6 px-6 py-12">
      <Link href="/" className="underline">
        Dreamer
      </Link>
      <h1 className="text-3xl font-semibold">
        {signedIn ? "You’re signed in" : page.title}
      </h1>
      {message && <p role="status">{message}</p>}
      {signedIn ? (
        <SignOutForm />
      ) : (
        <>
          <AuthForm key={authFlow} flow={authFlow} />
          <div className="flex flex-wrap gap-4">
            {page.links.map(({ flow, label }) => (
              <Link key={flow} href={`/auth/${flow}`} className="underline">
                {label}
              </Link>
            ))}
          </div>
        </>
      )}
    </main>
  );
}

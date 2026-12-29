import Link from "next/link";

export default function Home() {
  return (
    <main className="grid min-h-dvh place-items-center px-6 py-16 sm:px-10">
      <div className="w-full max-w-xl text-center">
        <h1 className="text-5xl font-semibold tracking-tight sm:text-7xl">
          Dreamer
        </h1>
        <p className="mx-auto mt-5 max-w-md text-lg leading-relaxed text-stone-600">
          Learn a hobby at your own pace with a roadmap and clear practice
          steps.
        </p>
        <div className="mt-6 flex justify-center gap-5">
          <Link href="/auth/sign-in" className="underline">
            Sign in
          </Link>
          <Link href="/auth/sign-up" className="underline">
            Create an account
          </Link>
        </div>
      </div>
    </main>
  );
}

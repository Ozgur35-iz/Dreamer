"use client";

import {
  useActionState,
  useEffect,
  useRef,
  useState,
  type FormEvent,
} from "react";
import {
  minimumPasswordLength,
  validateAuthForm,
  type AuthFlow,
  type AuthFormState,
} from "../../lib/auth/validation";
import {
  confirmEmail,
  requestPasswordReset,
  resetPassword,
  signIn,
  signOut,
  signUp,
} from "./actions";

const actions = {
  "sign-up": signUp,
  "sign-in": signIn,
  "forgot-password": requestPasswordReset,
  confirm: confirmEmail,
  "reset-password": resetPassword,
};

const submitLabels = {
  "sign-up": "Create account",
  "sign-in": "Sign in",
  "forgot-password": "Send reset link",
  confirm: "Confirm email",
  "reset-password": "Set new password",
};

const inputStyle =
  "mt-1 block w-full rounded border border-stone-400 bg-white px-3 py-2";
const buttonStyle =
  "rounded bg-stone-900 px-4 py-2 font-medium text-white disabled:opacity-60";

function FormFeedback({ error, message }: AuthFormState) {
  return (
    <>
      {error && (
        <p role="alert" className="text-red-800">
          {error}
        </p>
      )}
      {message && <p role="status">{message}</p>}
    </>
  );
}

export function AuthForm({ flow }: { flow: AuthFlow }) {
  const [clientError, setClientError] = useState<string>();
  const linkToken = useRef("");
  const usesLink = flow === "confirm" || flow === "reset-password";
  const setsPassword = flow === "sign-up" || flow === "reset-password";
  const showPassword = setsPassword || flow === "sign-in";

  function submitLink(state: AuthFormState, data: FormData) {
    data.set("tokenHash", linkToken.current);
    return actions[flow](state, data);
  }

  const [state, submit, pending] = useActionState(
    usesLink ? submitLink : actions[flow],
    {},
  );

  useEffect(() => {
    if (!usesLink) return;

    function readLink() {
      const params = new URLSearchParams(window.location.hash.slice(1));
      if (!params.has("token_hash")) return;

      linkToken.current = params.get("token_hash") ?? "";
      // Clearing a fragment leaves the current App Router route in place.
      History.prototype.replaceState.call(
        window.history,
        window.history.state,
        "",
        window.location.pathname + window.location.search,
      );
    }

    readLink();
    window.addEventListener("hashchange", readLink);
    return () => window.removeEventListener("hashchange", readLink);
  }, [usesLink]);

  function validate(event: FormEvent<HTMLFormElement>) {
    const data = new FormData(event.currentTarget);
    if (usesLink) data.set("tokenHash", linkToken.current);

    const error = validateAuthForm(flow, data);
    if (error) event.preventDefault();
    setClientError(error);
  }

  return (
    <form action={submit} onSubmit={validate} className="space-y-4">
      <FormFeedback
        error={clientError ?? state.error}
        message={clientError ? undefined : state.message}
      />
      {!usesLink && (
        <label className="block">
          Email address
          <input
            className={inputStyle}
            name="email"
            type="email"
            autoComplete="email"
            maxLength={254}
            required
          />
        </label>
      )}
      {showPassword && (
        <div>
          <label className="block">
            {flow === "reset-password" ? "New password" : "Password"}
            <input
              className={inputStyle}
              name="password"
              type="password"
              autoComplete={setsPassword ? "new-password" : "current-password"}
              minLength={setsPassword ? minimumPasswordLength : undefined}
              aria-describedby={setsPassword ? "password-hint" : undefined}
              required
            />
          </label>
          {setsPassword && (
            <span id="password-hint" className="text-sm text-stone-600">
              Use at least {minimumPasswordLength} characters.
            </span>
          )}
        </div>
      )}
      {flow === "reset-password" && (
        <label className="block">
          Confirm new password
          <input
            className={inputStyle}
            name="confirmPassword"
            type="password"
            autoComplete="new-password"
            required
          />
        </label>
      )}
      <button className={buttonStyle} disabled={pending}>
        {submitLabels[flow]}
      </button>
    </form>
  );
}

export function SignOutForm() {
  const [state, submit, pending] = useActionState(signOut, {});

  return (
    <form action={submit} className="space-y-4">
      <FormFeedback error={state.error} />
      <button className={buttonStyle} disabled={pending}>
        Sign out
      </button>
    </form>
  );
}

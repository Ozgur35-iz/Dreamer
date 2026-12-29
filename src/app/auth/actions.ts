"use server";

import { redirect } from "next/navigation";
import {
  invalidLinkMessage,
  readField,
  validateAuthForm,
  type AuthFormState,
} from "../../lib/auth/validation";
import { createClient, withTemporaryAuth } from "../../lib/supabase/server";

const signInError = { error: "Unable to sign in with those credentials." };
const confirmationResponse = {
  message:
    "If this address can be registered, we’ll send a confirmation email.",
};
const recoveryResponse = {
  message:
    "If an account exists for this address, we’ll send a password reset email.",
};

export async function signUp(
  _state: AuthFormState,
  data: FormData,
): Promise<AuthFormState> {
  const error = validateAuthForm("sign-up", data);
  if (error) return { error };

  try {
    await withTemporaryAuth((auth) =>
      auth.signUp({
        email: readField(data, "email").trim(),
        password: readField(data, "password"),
      }),
    );
  } catch {
    // Keep the response independent of account state and delivery outcome.
  }
  return confirmationResponse;
}

export async function signIn(
  _state: AuthFormState,
  data: FormData,
): Promise<AuthFormState> {
  const error = validateAuthForm("sign-in", data);
  if (error) return { error };

  try {
    const { auth } = await createClient();
    const result = await auth.signInWithPassword({
      email: readField(data, "email").trim(),
      password: readField(data, "password"),
    });
    if (result.error || !result.data.session) return signInError;
  } catch {
    return signInError;
  }

  redirect("/auth/sign-in");
}

export async function signOut(): Promise<AuthFormState> {
  const failure = { error: "Unable to sign out. Please try again." };

  try {
    const { auth } = await createClient();
    const result = await auth.signOut({ scope: "local" });
    if (result.error) return failure;
  } catch {
    return failure;
  }

  redirect("/auth/sign-in");
}

export async function requestPasswordReset(
  _state: AuthFormState,
  data: FormData,
): Promise<AuthFormState> {
  const error = validateAuthForm("forgot-password", data);
  if (error) return { error };

  try {
    await withTemporaryAuth((auth) =>
      auth.resetPasswordForEmail(readField(data, "email").trim()),
    );
  } catch {
    // Keep the response independent of account state and delivery outcome.
  }
  return recoveryResponse;
}

export async function confirmEmail(
  _state: AuthFormState,
  data: FormData,
): Promise<AuthFormState> {
  const error = validateAuthForm("confirm", data);
  if (error) return { error };

  const failure = {
    error: `${invalidLinkMessage} Return to sign-up to try again.`,
  };
  try {
    const result = await withTemporaryAuth((auth) =>
      auth.verifyOtp({
        token_hash: readField(data, "tokenHash"),
        type: "signup",
      }),
    );
    if (result.error || !result.data.session) return failure;
  } catch {
    return failure;
  }

  redirect("/auth/sign-in?status=confirmed");
}

export async function resetPassword(
  _state: AuthFormState,
  data: FormData,
): Promise<AuthFormState> {
  const error = validateAuthForm("reset-password", data);
  if (error) return { error };

  const failure = {
    error:
      "Unable to update your password. Request a new reset link and try again.",
  };
  try {
    const state = await withTemporaryAuth(async (auth) => {
      const verification = await auth.verifyOtp({
        token_hash: readField(data, "tokenHash"),
        type: "recovery",
      });
      if (verification.error || !verification.data.session) {
        return { error: `${invalidLinkMessage} Request a new reset link.` };
      }

      const update = await auth.updateUser({
        password: readField(data, "password"),
      });
      return update.error ? failure : null;
    });
    if (state) return state;
  } catch {
    return failure;
  }

  redirect("/auth/sign-in?status=reset");
}

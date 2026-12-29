export type AuthFlow =
  "sign-up" | "sign-in" | "forgot-password" | "confirm" | "reset-password";

export type AuthFormState = { error?: string; message?: string };

export const minimumPasswordLength = 12;
export const invalidLinkMessage =
  "This link is invalid, expired, or already used.";

export function readField(data: FormData, name: string) {
  const value = data.get(name);
  return typeof value === "string" ? value : "";
}

export function validateAuthForm(flow: AuthFlow, data: FormData) {
  if (flow === "confirm" || flow === "reset-password") {
    if (!/^[A-Za-z0-9_-]{1,512}$/.test(readField(data, "tokenHash"))) {
      return invalidLinkMessage;
    }
  } else {
    const email = readField(data, "email").trim();
    if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      return "Enter a valid email address.";
    }
  }

  const password = readField(data, "password");
  if (flow === "sign-in" && !password) return "Enter your password.";

  if (flow === "sign-up" || flow === "reset-password") {
    if ([...password].length < minimumPasswordLength) {
      return `Use at least ${minimumPasswordLength} characters for your password.`;
    }
  }

  if (
    flow === "reset-password" &&
    password !== readField(data, "confirmPassword")
  ) {
    return "Enter the same password in both fields.";
  }
}

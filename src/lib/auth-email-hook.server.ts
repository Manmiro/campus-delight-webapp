import { createHmac, timingSafeEqual } from "node:crypto";
import * as React from "react";
import { render } from "@react-email/render";
import { EmailChangeEmail } from "@/lib/email-templates/email-change";
import { InviteEmail } from "@/lib/email-templates/invite";
import { MagicLinkEmail } from "@/lib/email-templates/magic-link";
import { ReauthenticationEmail } from "@/lib/email-templates/reauthentication";
import { RecoveryEmail } from "@/lib/email-templates/recovery";
import { SignupEmail } from "@/lib/email-templates/signup";
import { APP_ORIGIN } from "@/lib/app-origin";

const SITE_NAME = "Campus Delight";
const MAX_TIMESTAMP_AGE_SECONDS = 300;
const AUTH_EMAIL_TYPES = [
  "signup",
  "invite",
  "magiclink",
  "recovery",
  "email_change",
  "reauthentication",
] as const;

export type AuthEmailAction = (typeof AUTH_EMAIL_TYPES)[number];

type HookPayload = {
  user?: { email?: unknown; new_email?: unknown };
  email_data?: {
    token?: unknown;
    token_new?: unknown;
    token_hash?: unknown;
    token_hash_new?: unknown;
    action_link?: unknown;
    redirect_to?: unknown;
    email_action_type?: unknown;
    site_url?: unknown;
    old_email?: unknown;
    new_email?: unknown;
  };
};

export type RenderedAuthEmail = {
  to: string;
  subject: string;
  html: string;
  text: string;
  label: AuthEmailAction;
};

function header(request: Request, name: string): string | null {
  return request.headers.get(name) ?? request.headers.get(name.toLowerCase());
}

function decodeHookSecret(value: string): Buffer {
  const encoded = value.replace(/^v1,whsec_/, "").replace(/^whsec_/, "");
  return Buffer.from(encoded, "base64");
}

/** Verifies the Standard Webhooks signature used by Supabase Auth hooks. */
export function verifySupabaseSendEmailHook(request: Request, rawBody: string): boolean {
  const secret = process.env["SEND_EMAIL_HOOK_SECRET"];
  const webhookId = header(request, "webhook-id");
  const timestamp = header(request, "webhook-timestamp");
  const signatureHeader = header(request, "webhook-signature");
  if (!secret || !webhookId || !timestamp || !signatureHeader) return false;

  const timestampSeconds = Number(timestamp);
  if (!Number.isInteger(timestampSeconds)) return false;
  if (Math.abs(Math.floor(Date.now() / 1000) - timestampSeconds) > MAX_TIMESTAMP_AGE_SECONDS)
    return false;

  const expected = createHmac("sha256", decodeHookSecret(secret))
    .update(`${webhookId}.${timestamp}.${rawBody}`)
    .digest();

  return signatureHeader.split(" ").some((candidate) => {
    const [version, encoded] = candidate.split(",", 2);
    if (version !== "v1" || !encoded) return false;
    try {
      const provided = Buffer.from(encoded, "base64");
      return provided.length === expected.length && timingSafeEqual(provided, expected);
    } catch {
      return false;
    }
  });
}

function stringValue(value: unknown): string {
  return typeof value === "string" ? value : "";
}

function actionLink(data: HookPayload["email_data"], action: AuthEmailAction): string {
  const provided = stringValue(data?.action_link);
  if (provided) return provided;
  if (action === "reauthentication") return "";

  const tokenHash = stringValue(
    action === "email_change" && stringValue(data?.token_hash_new)
      ? data?.token_hash_new
      : data?.token_hash,
  );
  const base = stringValue(data?.site_url) || APP_ORIGIN;
  const redirectTo = stringValue(data?.redirect_to) || APP_ORIGIN;
  if (!tokenHash) return redirectTo;

  const verifyUrl = new URL("/auth/v1/verify", process.env["SUPABASE_URL"] || base);
  verifyUrl.searchParams.set("token", tokenHash);
  verifyUrl.searchParams.set("type", action);
  verifyUrl.searchParams.set("redirect_to", redirectTo);
  return verifyUrl.toString();
}

export async function renderSupabaseAuthEmail(payload: HookPayload): Promise<RenderedAuthEmail> {
  const data = payload.email_data;
  const action = stringValue(data?.email_action_type) as AuthEmailAction;
  const hasSecureEmailChangePair =
    action === "email_change" &&
    Boolean(stringValue(data?.token_hash_new)) &&
    Boolean(stringValue(data?.token_new));
  const recipient = stringValue(
    hasSecureEmailChangePair ? payload.user?.email : payload.user?.new_email || payload.user?.email,
  );
  if (!recipient || !AUTH_EMAIL_TYPES.includes(action)) throw new Error("Invalid Supabase email hook payload");

  const url = actionLink(data, action);
  const oldEmail = stringValue(data?.old_email);
  const newEmail = stringValue(data?.new_email) || stringValue(payload.user?.new_email) || recipient;
  const token = stringValue(
    action === "email_change" && !hasSecureEmailChangePair ? data?.token_new : data?.token,
  );
  const common = { siteName: SITE_NAME };
  const entries: Record<AuthEmailAction, { subject: string; element: React.ReactElement }> = {
    signup: {
      subject: "Confirm your email — Campus Delight",
      element: React.createElement(SignupEmail, { ...common, siteUrl: APP_ORIGIN, recipient, confirmationUrl: url }),
    },
    invite: {
      subject: "You've been invited — Campus Delight",
      element: React.createElement(InviteEmail, { ...common, siteUrl: APP_ORIGIN, confirmationUrl: url }),
    },
    magiclink: {
      subject: "Your login link — Campus Delight",
      element: React.createElement(MagicLinkEmail, { ...common, confirmationUrl: url }),
    },
    recovery: {
      subject: "Reset your password — Campus Delight",
      element: React.createElement(RecoveryEmail, { ...common, confirmationUrl: url }),
    },
    email_change: {
      subject: "Confirm your new email — Campus Delight",
      element: React.createElement(EmailChangeEmail, {
        ...common,
        oldEmail,
        email: recipient,
        newEmail,
        confirmationUrl: url,
      }),
    },
    reauthentication: {
      subject: "Your verification code — Campus Delight",
      element: React.createElement(ReauthenticationEmail, { token }),
    },
  };

  const entry = entries[action];
  return {
    to: recipient,
    subject: entry.subject,
    html: await render(entry.element),
    text: await render(entry.element, { plainText: true }),
    label: action,
  };
}

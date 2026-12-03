import { createHmac } from "node:crypto";
import { renderSupabaseAuthEmail, verifySupabaseSendEmailHook } from "@/lib/auth-email-hook.server";

function signedRequest(body: string, secret: string) {
  const id = "msg_test";
  const timestamp = String(Math.floor(Date.now() / 1000));
  const encodedSecret = secret.replace(/^v1,whsec_/, "");
  const signature = createHmac("sha256", Buffer.from(encodedSecret, "base64"))
    .update(`${id}.${timestamp}.${body}`)
    .digest("base64");
  return new Request("https://campusdelight.net/api/auth/send-email", {
    method: "POST",
    headers: {
      "webhook-id": id,
      "webhook-timestamp": timestamp,
      "webhook-signature": `v1,${signature}`,
    },
    body,
  });
}

test("accepts a current Supabase Standard Webhooks signature", () => {
  const secret = `v1,whsec_${Buffer.from("test-secret").toString("base64")}`;
  const body = JSON.stringify({ ok: true });
  vi.stubEnv("SEND_EMAIL_HOOK_SECRET", secret);
  expect(verifySupabaseSendEmailHook(signedRequest(body, secret), body)).toBe(true);
});

test("renders the six Supabase auth actions through app-owned templates", async () => {
  for (const action of ["signup", "invite", "magiclink", "recovery", "email_change", "reauthentication"] as const) {
    const email = await renderSupabaseAuthEmail({
      user: { email: "student@example.com" },
      email_data: {
        email_action_type: action,
        token: "123456",
        token_hash: "hash",
        token_hash_new: "new-hash",
        redirect_to: "https://campusdelight.net/auth",
        site_url: "https://campusdelight.net",
        old_email: "old@example.com",
        new_email: "student@example.com",
      },
    });
    expect(email.to).toBe("student@example.com");
    expect(email.html).toContain("Campus Delight");
    expect(email.text).toContain("Campus Delight");
  }
});

import { createFileRoute } from "@tanstack/react-router";
import { sendAuthEmailViaPingram } from "@/lib/auth-email-delivery.server";
import {
  renderSupabaseAuthEmail,
  verifySupabaseSendEmailHook,
} from "@/lib/auth-email-hook.server";

export const Route = createFileRoute("/api/auth/send-email")({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const rawBody = await request.text();
        if (!verifySupabaseSendEmailHook(request, rawBody))
          return Response.json({ error: "Unauthorized" }, { status: 401 });

        const webhookId = request.headers.get("webhook-id")?.trim();
        if (!webhookId || webhookId.length > 200)
          return Response.json({ error: "Unauthorized" }, { status: 401 });

        const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
        const serviceRpc = supabaseAdmin.rpc as unknown as (name: string, args: Record<string, unknown>) => Promise<{
          data: boolean | null;
          error: { message: string } | null;
        }>;
        const { data: claimed, error: claimError } = await serviceRpc("claim_auth_email_webhook", {
          p_webhook_id: webhookId,
          p_ttl_seconds: 600,
        });
        if (claimError) {
          console.error("Supabase Auth email webhook claim failed", claimError.message);
          return Response.json({ error: "Email delivery temporarily unavailable" }, { status: 503 });
        }
        // A duplicate is already being delivered or was delivered successfully.
        // Acknowledge it so the provider does not keep replaying the same email.
        if (!claimed) return Response.json({ success: true, duplicate: true });

        try {
          const rendered = await renderSupabaseAuthEmail(JSON.parse(rawBody));
          const result = await sendAuthEmailViaPingram(rendered);
          return Response.json({ success: true, ...result });
        } catch (error) {
          console.error(
            "Supabase Auth email hook failed",
            error instanceof Error ? error.message : error,
          );
          await serviceRpc("release_auth_email_webhook", { p_webhook_id: webhookId });
          return Response.json({ error: "Email provider failed" }, { status: 502 });
        }
      },
    },
  },
});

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

        try {
          const rendered = await renderSupabaseAuthEmail(JSON.parse(rawBody));
          const result = await sendAuthEmailViaPingram(rendered);
          return Response.json({ success: true, ...result });
        } catch (error) {
          console.error(
            "Supabase Auth email hook failed",
            error instanceof Error ? error.message : error,
          );
          return Response.json({ error: "Email provider failed" }, { status: 502 });
        }
      },
    },
  },
});

import { createFileRoute, redirect, Outlet } from "@tanstack/react-router";
import { supabase } from "@/integrations/supabase/client";
import { restoreSessionWithTimeout } from "@/lib/session-restore";

export const Route = createFileRoute("/_authenticated")({
  ssr: false,
  beforeLoad: async () => {
    // getSession reads the saved session and refreshes an expired token, but a
    // stalled launch must eventually hand control back to the sign-in screen.
    const { session, timedOut } = await restoreSessionWithTimeout();
    if (timedOut) {
      throw redirect({ to: "/auth", search: { mode: "signin", ref: "", session: "timeout" } });
    }
    const data = { user: session?.user ?? null };
    if (!data.user) {
      throw redirect({ to: "/auth", search: { mode: "signin", ref: "" } });
    }
    const { data: profile } = await supabase.from("profiles").select("is_active").eq("id", data.user.id).maybeSingle();
    if (profile?.is_active === false) {
      await supabase.auth.signOut();
      throw redirect({ to: "/" });
    }
  },
  component: () => <Outlet />,
});

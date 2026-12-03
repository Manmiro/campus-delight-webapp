import { useCallback, useEffect, useState } from "react";
import { useServerFn } from "@tanstack/react-start";
import { getMyRole } from "@/lib/roles.functions";
import { hasConfirmedEmail } from "@/lib/auth-rules";
import { restoreSessionWithTimeout } from "@/lib/session-restore";

export type SessionHome = "/admin" | "/outlet" | "/dashboard";
export type SessionHomeStatus = "checking" | "signedOut" | "signedIn" | "timedOut";

export const roleHome = (role: string): SessionHome =>
  role === "central_admin" ? "/admin" : role.startsWith("outlet") ? "/outlet" : "/dashboard";

/** Reads the saved session on this device (refreshing it if expired) and resolves the user's home. */
export function useSessionHome() {
  const getRole = useServerFn(getMyRole);
  const [attempt, setAttempt] = useState(0);
  const [state, setState] = useState<{ status: SessionHomeStatus; home: SessionHome | null }>({ status: "checking", home: null });
  const retry = useCallback(() => {
    setState({ status: "checking", home: null });
    setAttempt((value) => value + 1);
  }, []);

  useEffect(() => {
    let active = true;
    void (async () => {
      const { session, timedOut } = await restoreSessionWithTimeout();
      if (timedOut) {
        if (active) setState({ status: "timedOut", home: null });
        return;
      }
      const user = session?.user;
      if (!user || !hasConfirmedEmail(user)) {
        if (active) setState({ status: "signedOut", home: null });
        return;
      }
      let home: SessionHome = "/dashboard";
      try { home = roleHome(await getRole()); } catch { /* fall back to the customer dashboard */ }
      if (active) setState({ status: "signedIn", home });
    })().catch(() => { if (active) setState({ status: "signedOut", home: null }); });
    return () => { active = false; };
  }, [attempt, getRole]);

  return { ...state, retry };
}

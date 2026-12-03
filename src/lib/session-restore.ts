import { supabase } from "@/integrations/supabase/client";

/** Maximum time a saved-session read may keep the app in its restore state. */
export const SESSION_RESTORE_TIMEOUT_MS = 10_000;

const SESSION_RESTORE_TIMEOUT = Symbol("session-restore-timeout");

type GetSession = typeof supabase.auth.getSession;

/**
 * Reads the saved Supabase session without allowing a stalled storage/network
 * request to hold the app on an indeterminate loading screen forever.
 */
export async function restoreSessionWithTimeout(
  timeoutMs = SESSION_RESTORE_TIMEOUT_MS,
  getSession: GetSession = () => supabase.auth.getSession(),
) {
  let timeoutId: ReturnType<typeof setTimeout> | undefined;
  const timeout = new Promise<never>((_, reject) => {
    timeoutId = setTimeout(() => reject(SESSION_RESTORE_TIMEOUT), timeoutMs);
  });

  try {
    const { data } = await Promise.race([getSession(), timeout]);
    return { session: data.session, timedOut: false as const };
  } catch (error) {
    if (error === SESSION_RESTORE_TIMEOUT) {
      return { session: null, timedOut: true as const };
    }
    throw error;
  } finally {
    if (timeoutId !== undefined) clearTimeout(timeoutId);
  }
}

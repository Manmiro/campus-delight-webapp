import { describe, expect, it, vi } from "vitest";

const mocks = vi.hoisted(() => ({ getSession: vi.fn() }));

vi.mock("@/integrations/supabase/client", () => ({
  supabase: { auth: { getSession: mocks.getSession } },
}));

import { restoreSessionWithTimeout } from "@/lib/session-restore";

describe("session restore", () => {
  it("returns a session when the saved-session read resolves", async () => {
    const session = { user: { id: "student-1" } };
    mocks.getSession.mockResolvedValueOnce({ data: { session } });

    await expect(restoreSessionWithTimeout(100, mocks.getSession)).resolves.toEqual({
      session,
      timedOut: false,
    });
  });

  it("returns a recovery result when the saved-session read stalls", async () => {
    vi.useFakeTimers();
    try {
      mocks.getSession.mockReturnValueOnce(new Promise(() => {}));
      const result = restoreSessionWithTimeout(100, mocks.getSession);

      await vi.advanceTimersByTimeAsync(100);

      await expect(result).resolves.toEqual({ session: null, timedOut: true });
    } finally {
      vi.useRealTimers();
    }
  });
});

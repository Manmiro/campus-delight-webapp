import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { sendVerificationSms } from "@/lib/sms.server";

afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllEnvs();
});
describe("Termii verification delivery", () => {
  beforeEach(() => {
    vi.stubEnv("TERMII_BASE_URL", "https://api.ng.termii.com");
    vi.stubEnv("TERMII_SENDER_ID", "CampusDelight");
    vi.stubEnv("TERMII_CHANNEL", "dnd");
  });
  it("sends the SMS server-side and returns only acceptance tracking", async () => {
    const call = vi
      .spyOn(globalThis, "fetch")
      .mockResolvedValue(new Response(JSON.stringify({ code: "ok", message_id: "termii-1" })));
    expect(await sendVerificationSms("test-key", "08030000000", "01234")).toEqual({
      trackingId: "termii-1",
    });
    expect(call.mock.calls[0]?.[0]).toBe("https://api.ng.termii.com/api/sms/send");
    const request = call.mock.calls[0]?.[1];
    const body = JSON.parse(String(request?.body));
    expect(body).toMatchObject({
      api_key: "test-key",
      to: "2348030000000",
      from: "CampusDelight",
      sms: verificationMessageForTest(),
      type: "plain",
      channel: "dnd",
    });
  });
  it("rejects provider HTTP errors without echoing the key or code", async () => {
    vi.spyOn(console, "error").mockImplementation(() => {});
    vi.spyOn(globalThis, "fetch").mockResolvedValue(
      new Response("invalid test-key 01234", { status: 401 }),
    );
    await expect(sendVerificationSms("test-key", "08030000000", "01234")).rejects.toThrow(
      "SMS provider failed [401]: invalid [redacted] [redacted]",
    );
  });
  it("rejects failures inside successful HTTP responses", async () => {
    vi.spyOn(console, "error").mockImplementation(() => {});
    vi.spyOn(globalThis, "fetch").mockResolvedValue(
      new Response(JSON.stringify({ code: "error", error: { code: "no_balance" } })),
    );
    await expect(sendVerificationSms("test-key", "08030000000", "01234")).rejects.toThrow(
      "no_balance",
    );
  });
});
function verificationMessageForTest() {
  return "Your Campus Delight verification code is 01234. It expires in 5 minutes. Do not share this code.";
}

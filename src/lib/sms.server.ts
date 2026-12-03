import { smsPhone, verificationMessage } from "@/lib/sms-rules";

export async function sendVerificationSms(apiKey: string, phone: string, code: string) {
  const baseUrl = process.env["TERMII_BASE_URL"]?.replace(/\/+$/, "");
  const senderId = process.env["TERMII_SENDER_ID"];
  const channel = process.env["TERMII_CHANNEL"] ?? "dnd";
  if (!baseUrl || !senderId)
    throw new Error("TERMII_BASE_URL and TERMII_SENDER_ID are not configured");
  if (channel !== "dnd" && channel !== "generic")
    throw new Error("TERMII_CHANNEL must be dnd or generic");

  const destination = smsPhone(phone).replace(/^\+/, "");
  const message = verificationMessage(code);
  const response = await fetch(`${baseUrl}/api/sms/send`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      api_key: apiKey,
      to: destination,
      from: senderId,
      sms: message,
      type: "plain",
      channel,
    }),
    signal: AbortSignal.timeout(20000),
  });
  const raw = await response.text();
  const safe = raw
    .split(apiKey)
    .join("[redacted]")
    .split(code)
    .join("[redacted]")
    .split(phone)
    .join("[redacted]")
    .split(smsPhone(phone))
    .join("[redacted]")
    .split(destination)
    .join("[redacted]")
    .split(message)
    .join("[redacted]");
  if (!response.ok) {
    console.error(`Termii request failed [${response.status}]: ${safe}`);
    throw new Error(`SMS provider failed [${response.status}]: ${safe}`);
  }
  let result: unknown;
  try {
    result = raw ? JSON.parse(raw) : undefined;
  } catch {
    throw new Error("SMS provider returned invalid JSON");
  }
  if (!result || typeof result !== "object" || Array.isArray(result))
    throw new Error("SMS provider returned an invalid response");
  if ("error" in result && result.error) {
    console.error(`Termii request failed [${response.status}]: ${safe}`);
    throw new Error(`SMS provider failed [${response.status}]: ${safe}`);
  }
  const trackingId =
    "message_id" in result && typeof result.message_id === "string"
      ? result.message_id
      : "message_id_str" in result && typeof result.message_id_str === "string"
        ? result.message_id_str
        : undefined;
  const providerCode =
    "code" in result && typeof result.code === "string" ? result.code : undefined;
  if (providerCode !== "ok" || !trackingId)
    throw new Error("SMS provider did not confirm acceptance");
  return { trackingId };
}

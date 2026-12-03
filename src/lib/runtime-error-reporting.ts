export function reportRuntimeError(error: unknown, context: Record<string, unknown> = {}) {
  const details = error instanceof Error ? error.message : describeThrown(error);
  console.error("Application runtime error", { message: details, ...context });
}

function describeThrown(error: unknown): string {
  if (error instanceof Response) return `Response ${error.status}${error.url ? ` at ${error.url}` : ""}`;
  if (typeof error === "string") return error;
  if (error && typeof error === "object" && "message" in error && typeof error.message === "string")
    return error.message;
  try {
    return JSON.stringify(error)?.slice(0, 2000) ?? String(error);
  } catch {
    return String(error);
  }
}

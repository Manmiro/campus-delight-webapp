/** The canonical public origin used in links generated outside the browser. */
export const APP_ORIGIN =
  process.env["APP_ORIGIN"] ??
  import.meta.env["VITE_APP_ORIGIN"] ??
  "https://campusdelight.net";

export function isLocalAppOrigin(origin: string): boolean {
  try {
    const url = new URL(origin);
    return ["localhost", "127.0.0.1"].includes(url.hostname);
  } catch {
    return false;
  }
}

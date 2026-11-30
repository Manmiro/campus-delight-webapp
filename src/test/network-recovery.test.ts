import { afterEach, describe, expect, it, vi } from "vitest";
import { recoverNetworkRead } from "@/lib/network-recovery";

afterEach(() => vi.useRealTimers());

describe("dashboard network recovery", () => {
  it("recovers an interrupted safe read", async () => {
    vi.useFakeTimers();
    const read = vi.fn().mockRejectedValueOnce(new TypeError("Failed to fetch")).mockResolvedValue("central_admin");
    const result = recoverNetworkRead(read);
    await vi.runAllTimersAsync();
    expect(await result).toBe("central_admin");
    expect(read).toHaveBeenCalledTimes(2);
  });
  it("stops after three attempts", async () => {
    vi.useFakeTimers();
    const failure = new TypeError("Failed to fetch");
    const read = vi.fn().mockRejectedValue(failure);
    const result = expect(recoverNetworkRead(read)).rejects.toBe(failure);
    await vi.runAllTimersAsync();
    await result;
    expect(read).toHaveBeenCalledTimes(3);
  });
  it("never retries or replaces an authorization failure", async () => {
    const failure = new Error("Forbidden");
    const read = vi.fn().mockRejectedValue(failure);
    await expect(recoverNetworkRead(read)).rejects.toBe(failure);
    expect(read).toHaveBeenCalledTimes(1);
  });
  it("returns successful reads without extra requests", async () => {
    const read = vi.fn().mockResolvedValue("customer");
    expect(await recoverNetworkRead(read)).toBe("customer");
    expect(read).toHaveBeenCalledTimes(1);
  });
});
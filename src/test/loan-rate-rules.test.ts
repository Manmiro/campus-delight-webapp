import { describe, expect, it } from "vitest";
import { loanRateSchema, outletLoanChargeKobo, outletLoanRate, parseLoanRate } from "@/lib/loan-rate-rules";

describe("outlet loan quotes", () => {
  it.each([[7,9],[14,18],[30,37]] as const)("selects the outlet's %i-day rate", (term,rate) => {
    expect(outletLoanRate({loan_rate_7d_pct:9,loan_rate_14d_pct:18,loan_rate_30d_pct:37},term)).toBe(rate);
  });
  it("rounds only fractional kobo upwards", () => expect(outletLoanChargeKobo(100001,9)).toBe(9001));
  it("supports interest-free outlets", () => expect(outletLoanChargeKobo(100001,0)).toBe(0));
  it.each(["", "-1", "101", "1.5", "abc"])("rejects invalid input %s", value => expect(parseLoanRate(value)).toBeNull());
  it.each([0,100])("accepts boundary %i", rate => expect(loanRateSchema.parse(rate)).toBe(rate));
});

import { z } from "zod";
import type { LoanTermDays } from "./prd-rules";

export const loanRateSchema = z.number().int().min(0).max(100);
export type OutletLoanRates = {
  loan_rate_7d_pct: number;
  loan_rate_14d_pct: number;
  loan_rate_30d_pct: number;
};

export function outletLoanRate(rates: OutletLoanRates, term: LoanTermDays): number {
  return term === 7 ? rates.loan_rate_7d_pct : term === 14 ? rates.loan_rate_14d_pct : rates.loan_rate_30d_pct;
}

export function parseLoanRate(value: string): number | null {
  if (!/^\d+$/.test(value.trim())) return null;
  const result = loanRateSchema.safeParse(Number(value));
  return result.success ? result.data : null;
}

export function outletLoanChargeKobo(principalKobo: number, rate: number): number {
  loanRateSchema.parse(rate);
  if (!Number.isSafeInteger(principalKobo) || principalKobo < 0) throw new Error("Invalid principal");
  return Number((BigInt(principalKobo) * BigInt(rate) + 99n) / 100n);
}

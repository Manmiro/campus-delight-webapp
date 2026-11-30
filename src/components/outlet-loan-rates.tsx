import { useState } from "react";
import { useMutation, useQueryClient, useSuspenseQuery } from "@tanstack/react-query";
import { useServerFn } from "@tanstack/react-start";
import { Save, RotateCcw } from "lucide-react";
import { toast } from "sonner";
import { adminUpdateOutlet, type adminListOutlets } from "@/lib/admin.functions";
import { adminOutletsQuery } from "@/lib/admin-outlets-query";
import { parseLoanRate } from "@/lib/loan-rate-rules";
import { showFoodieError } from "@/lib/foodie-errors";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

type Outlet = Awaited<ReturnType<typeof adminListOutlets>>[number];

function OutletRateForm({ outlet }: { outlet: Outlet }) {
  const qc = useQueryClient();
  const updateOutlet = useServerFn(adminUpdateOutlet);
  const current = [outlet.loan_rate_7d_pct, outlet.loan_rate_14d_pct, outlet.loan_rate_30d_pct] as const;
  const [draft, setDraft] = useState(current.map(String));
  const parsed = draft.map(parseLoanRate);
  const changed = parsed.some((rate, index) => rate !== current[index]);
  const valid = parsed.every((rate) => rate !== null);
  const save = useMutation({
    mutationFn: () => {
      const [loanRate7dPct, loanRate14dPct, loanRate30dPct] = parsed;
      if (loanRate7dPct == null || loanRate14dPct == null || loanRate30dPct == null) {
        throw new Error("Enter whole Pay Later rates from 0 to 100");
      }
      return updateOutlet({ data: { outletId: outlet.id, loanRate7dPct, loanRate14dPct, loanRate30dPct } });
    },
    onSuccess: async () => {
      toast.success(`Pay Later rates updated for ${outlet.name}`);
      await Promise.all([
        qc.invalidateQueries({ queryKey: ["admin", "outlets-list"] }),
        qc.invalidateQueries({ queryKey: ["delivery-fee"] }),
      ]);
    },
    onError: (error) => showFoodieError(error, "Could not update Pay Later rates"),
  });

  return (
    <form aria-label={`Pay Later rates for ${outlet.name}`} className="grid min-w-0 gap-4 border-b py-5 lg:grid-cols-[minmax(0,1fr)_minmax(0,2fr)_auto] lg:items-end" onSubmit={(event) => { event.preventDefault(); if (valid && changed && !save.isPending) save.mutate(); }}>
      <div className="min-w-0">
        <h3 className="break-words font-semibold">{outlet.name}</h3>
        <p className="text-xs text-muted-foreground">{outlet.code} · {outlet.status}</p>
      </div>
      <div className="grid min-w-0 grid-cols-3 gap-3">
        {([7, 14, 30] as const).map((days, index) => (
          <div key={days} className="min-w-0">
            <Label htmlFor={`rate-${outlet.id}-${days}`} className="text-xs">{days} days (%)</Label>
            <Input id={`rate-${outlet.id}-${days}`} className="mt-1" type="number" inputMode="numeric" min={0} max={100} step={1} value={draft[index] ?? ""} aria-invalid={parsed[index] === null} disabled={save.isPending} onChange={(event) => setDraft((values) => values.map((value, i) => i === index ? event.target.value : value))} />
          </div>
        ))}
      </div>
      <div className="flex items-center gap-2">
        <Button type="submit" disabled={!valid || !changed || save.isPending}><Save className="h-4 w-4" />{save.isPending ? "Saving…" : "Save rates"}</Button>
        <Button type="button" variant="ghost" size="icon" aria-label={`Reset rates for ${outlet.name}`} title="Reset unsaved changes" disabled={!changed || save.isPending} onClick={() => setDraft(current.map(String))}><RotateCcw className="h-4 w-4" /></Button>
      </div>
    </form>
  );
}

export function OutletLoanRates() {
  const { data: outlets } = useSuspenseQuery(adminOutletsQuery);
  return (
    <section aria-labelledby="outlet-rates-heading" className="min-w-0">
      <h2 id="outlet-rates-heading" className="font-display text-lg font-semibold">Outlet Pay Later rates</h2>
      <p className="mt-1 text-sm text-muted-foreground">New loans only; existing loans keep their accepted charges. Whole percentages from 0–100%.</p>
      {outlets.length === 0 && <p className="py-6 text-sm text-muted-foreground">No outlets yet.</p>}
      {outlets.map((outlet) => <OutletRateForm key={`${outlet.id}-${outlet.loan_rate_7d_pct}-${outlet.loan_rate_14d_pct}-${outlet.loan_rate_30d_pct}`} outlet={outlet} />)}
    </section>
  );
}
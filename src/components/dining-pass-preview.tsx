import { Sparkles } from "lucide-react";

type Props = {
  name: string;
  outletName: string;
  tokens: number;
  /** 0–100; starts above zero so students feel they've already begun. */
  progress: number;
  stamped: boolean;
};

/** Live "Foodie Dining Pass" that fills in as the student signs up. */
export function DiningPassPreview({ name, outletName, tokens, progress, stamped }: Props) {
  return (
    <div
      className="relative mb-5 overflow-hidden rounded-2xl border border-golden/40 bg-linear-to-br from-primary to-primary/80 p-4 text-primary-foreground shadow-glow animate-in fade-in slide-in-from-top-4 duration-500"
      aria-label="Your Campus Delight dining pass"
    >
      <div className="pointer-events-none absolute -top-10 -right-10 size-32 rounded-full bg-golden/30 blur-2xl" aria-hidden="true" />
      <div className="grid grid-cols-[minmax(0,1fr)_auto] items-start gap-3">
        <div className="min-w-0">
          <p className="text-[10px] font-bold uppercase tracking-[0.2em] opacity-80">Campus Delight · Dining pass</p>
          <p key={name || "empty"} className="mt-1 truncate font-display text-xl font-bold animate-in fade-in slide-in-from-bottom-1 duration-200">
            {name || "Your name here"}
          </p>
          <p className="truncate text-xs opacity-85">{outletName || "Pick your campus kitchen"}</p>
        </div>
        <div className="shrink-0 rounded-xl bg-background/15 px-3 py-2 text-right">
          <p className="flex items-center justify-end gap-1 text-[10px] font-semibold uppercase opacity-80"><Sparkles className="size-3" aria-hidden="true" />Welcome</p>
          <p className="font-display text-lg font-bold leading-tight">{tokens.toLocaleString("en-NG")}</p>
          <p className="text-[10px] opacity-80">tokens</p>
        </div>
      </div>
      {stamped && (
        <span className="absolute right-24 bottom-7 rotate-[-12deg] rounded-md border-2 border-golden px-2 py-0.5 text-[10px] font-black uppercase tracking-wider text-golden-foreground bg-golden/90 animate-in zoom-in-150 fade-in duration-300">
          Kitchen picked
        </span>
      )}
      <div className="mt-4">
        <div className="flex justify-between text-[10px] font-semibold uppercase opacity-85">
          <span>Pass ready</span>
          <span>{progress}%</span>
        </div>
        <div className="mt-1 h-2 overflow-hidden rounded-full bg-background/20" role="progressbar" aria-valuenow={progress} aria-valuemin={0} aria-valuemax={100} aria-label="Sign-up progress">
          <div className="h-full rounded-full bg-golden transition-[width] duration-700 ease-out" style={{ width: `${progress}%` }} />
        </div>
      </div>
    </div>
  );
}

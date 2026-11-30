import { useState } from "react";
import { Link, useRouter, type ErrorComponentProps } from "@tanstack/react-router";
import { RefreshCw } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Logo } from "@/components/app-shell";
import { formatFoodieError } from "@/lib/foodie-errors";

export function DashboardLoadError({ error }: ErrorComponentProps) {
  const router = useRouter();
  const [retrying, setRetrying] = useState(false);
  const copy = formatFoodieError(error);

  async function retry() {
    setRetrying(true);
    try {
      await router.invalidate({ sync: true });
    } finally {
      setRetrying(false);
    }
  }

  return (
    <main className="flex min-h-dvh flex-col items-center justify-center gap-6 bg-background px-4 text-center">
      <Logo size="md" />
      <div className="w-full max-w-md space-y-3" role="alert">
        <h1 className="font-display text-xl font-semibold">Your dashboard couldn’t connect</h1>
        <p className="text-sm text-muted-foreground">{copy.description}</p>
        <div className="flex flex-wrap justify-center gap-3 pt-3">
          <Button onClick={() => void retry()} disabled={retrying}>
            <RefreshCw className={retrying ? "animate-spin" : ""} />
            {retrying ? "Reconnecting…" : "Try again"}
          </Button>
          <Button asChild variant="outline"><Link to="/">Go home</Link></Button>
        </div>
      </div>
    </main>
  );
}
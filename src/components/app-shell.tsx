import { useState, type ReactNode } from "react";
import { Link, useNavigate } from "@tanstack/react-router";
import { useQueryClient } from "@tanstack/react-query";
import { ChevronDown, LogOut, Menu } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Sheet, SheetContent, SheetTitle, SheetTrigger } from "@/components/ui/sheet";
import { supabase } from "@/integrations/supabase/client";
import { cn } from "@/lib/utils";
import logoImg from "@/assets/logo";
import { ThemeToggle } from "@/components/theme-toggle";
import { DelightToggle } from "@/components/delight-toggle";

export type NavItem = { to: string; label: string; icon: ReactNode; exact?: boolean };
export type NavSectionTone = "core" | "credit" | "rewards" | "account" | "workspace";
export type NavSection = {
  id: string;
  label: string;
  description: string;
  icon: ReactNode;
  tone: NavSectionTone;
  items: NavItem[];
};

const sectionStyles: Record<NavSectionTone, { badge: string; icon: string; line: string }> = {
  core: {
    badge: "bg-primary/10 text-primary",
    icon: "bg-gradient-brand text-primary-foreground shadow-sm",
    line: "border-primary/20",
  },
  credit: {
    badge: "bg-golden/15 text-golden-foreground",
    icon: "bg-golden text-golden-foreground shadow-sm",
    line: "border-golden/30",
  },
  rewards: {
    badge: "bg-accent text-accent-foreground",
    icon: "bg-accent text-accent-foreground shadow-sm",
    line: "border-accent-foreground/15",
  },
  account: {
    badge: "bg-secondary text-secondary-foreground",
    icon: "bg-secondary text-secondary-foreground shadow-sm",
    line: "border-secondary-foreground/15",
  },
  workspace: {
    badge: "bg-muted text-muted-foreground",
    icon: "bg-muted text-muted-foreground shadow-sm",
    line: "border-border",
  },
};

export function Logo({ size = "sm" }: { size?: "sm" | "md" }) {
  return (
    <span className="flex min-w-0 items-center gap-2">
      <img src={logoImg.url} decoding="async" alt="Campus Delight logo" className={`shrink-0 rounded-full ${size === "sm" ? "h-8 w-8" : "h-10 w-10"}`} />
      <span className={`min-w-0 font-display font-bold ${size === "sm" ? "text-sm" : "text-lg"}`}>Campus Delight</span>
    </span>
  );
}

async function signOut(queryClient: ReturnType<typeof useQueryClient>, navigate: () => void) {
  await queryClient.cancelQueries();
  queryClient.clear();
  await supabase.auth.signOut();
  navigate();
}

function SidebarNavigation({ sections, nav, instanceId, onNavigate }: { sections?: NavSection[] | undefined; nav?: NavItem[] | undefined; instanceId: string; onNavigate?: () => void }) {
  const [openSections, setOpenSections] = useState<Record<string, boolean>>(() =>
    Object.fromEntries((sections ?? [{ id: "all", items: nav ?? [] }]).map((section) => [section.id, true])),
  );

  const groupedSections: NavSection[] = sections ?? [{
    id: "all",
    label: "Navigation",
    description: "Everything in one place",
    icon: null,
    tone: "core",
    items: nav ?? [],
  }];

  if (!sections) {
    return (
      <nav aria-label="Main navigation" className="space-y-1">
        {(nav ?? []).map((item) => (
          <Link
            key={item.to}
            to={item.to}
            activeOptions={{ exact: item.exact ?? false }}
            className="group flex items-center gap-3 rounded-2xl px-3 py-2.5 text-sm font-medium text-muted-foreground transition-all hover:bg-secondary hover:text-secondary-foreground [&.active]:bg-primary [&.active]:text-primary-foreground [&.active]:font-semibold [&.active]:shadow-glow"
            onClick={onNavigate}
          >
            <span className="grid h-7 w-7 shrink-0 place-items-center rounded-xl bg-muted group-[.active]:bg-primary-foreground/20">{item.icon}</span>
            <span className="min-w-0">{item.label}</span>
          </Link>
        ))}
      </nav>
    );
  }

  return (
    <nav aria-label="Main navigation" className="space-y-3">
      {groupedSections.map((section, sectionIndex) => {
        const styles = sectionStyles[section.tone];
        const isOpen = openSections[section.id] ?? true;
        const contentId = `${instanceId}-${section.id}-links`;

        return (
          <section
            key={section.id}
            className={`overflow-hidden rounded-2xl border bg-card/70 ${styles.line} motion-safe:animate-in motion-safe:fade-in motion-safe:slide-in-from-left-2 motion-safe:duration-500`}
            style={{ animationDelay: `${sectionIndex * 70}ms` }}
          >
            <button
              type="button"
              className="group flex w-full items-center gap-2.5 px-2.5 py-2 text-left outline-none transition-colors hover:bg-muted/60 focus-visible:ring-2 focus-visible:ring-ring"
              aria-expanded={isOpen}
              aria-controls={contentId}
              onClick={() => setOpenSections((current) => ({ ...current, [section.id]: !isOpen }))}
            >
              <span className={`grid size-8 shrink-0 place-items-center rounded-xl ${styles.badge} transition-transform duration-300 group-hover:rotate-6 group-hover:scale-105`}>
                {section.icon}
              </span>
              <span className="min-w-0 flex-1">
                <span className="block text-[0.7rem] font-extrabold uppercase tracking-[0.14em] text-foreground/75">{section.label}</span>
                <span className="block truncate text-[0.68rem] text-muted-foreground">{section.description}</span>
              </span>
              <span className="flex size-6 shrink-0 items-center justify-center rounded-full bg-muted/70 text-muted-foreground transition-transform duration-300" style={{ transform: isOpen ? "rotate(0deg)" : "rotate(-90deg)" }}>
                <ChevronDown className="size-3.5" aria-hidden="true" />
              </span>
            </button>

            <div id={contentId} className={`grid transition-[grid-template-rows,opacity] duration-300 ease-out ${isOpen ? "grid-rows-[1fr] opacity-100" : "grid-rows-[0fr] opacity-0"}`}>
              <div className="min-h-0 overflow-hidden">
                <div className="space-y-1 px-1.5 pb-1.5">
                  {section.items.map((item) => (
                    <Link
                      key={item.to}
                      to={item.to}
                      activeOptions={{ exact: item.exact ?? false }}
                      className="group relative flex items-center gap-3 rounded-xl px-2.5 py-2 text-sm font-medium text-muted-foreground transition-all duration-200 hover:-translate-y-0.5 hover:bg-secondary hover:text-secondary-foreground [&.active]:bg-primary [&.active]:text-primary-foreground [&.active]:font-semibold [&.active]:shadow-glow"
                      onClick={() => {
                        setOpenSections((current) => ({ ...current, [section.id]: true }));
                        onNavigate?.();
                      }}
                    >
                      <span className="absolute left-0 h-5 w-0.5 rounded-full bg-primary opacity-0 transition-all duration-200 group-hover:h-7 group-hover:opacity-50 group-[.active]:h-7 group-[.active]:opacity-100" aria-hidden="true" />
                      <span className={`grid size-7 shrink-0 place-items-center rounded-lg bg-muted transition-all duration-200 group-hover:scale-110 group-hover:rotate-3 group-[.active]:bg-primary-foreground/20 ${styles.icon}`}>
                        {item.icon}
                      </span>
                      <span className="min-w-0 truncate">{item.label}</span>
                    </Link>
                  ))}
                </div>
              </div>
            </div>
          </section>
        );
      })}
    </nav>
  );
}

export function AppShell({
  nav,
  navSections,
  title,
  subtitle,
  showHeader = true,
  children,
}: {
  nav?: NavItem[];
  navSections?: NavSection[];
  title: string;
  subtitle?: string;
  showHeader?: boolean;
  children: ReactNode;
}) {
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  const [open, setOpen] = useState(false);

  const renderNav = (instanceId: string) => (
    <SidebarNavigation
      {...(navSections ? { sections: navSections } : {})}
      {...(nav ? { nav } : {})}
      instanceId={instanceId}
      onNavigate={() => setOpen(false)}
    />
  );

  const doSignOut = () => void signOut(queryClient, () => navigate({ to: "/", replace: true }));

  return (
    <div className="min-h-screen bg-canvas">
      {/* Mobile top bar */}
      <header className="sticky top-0 z-40 grid grid-cols-[minmax(0,1fr)_auto] items-center gap-3 border-b border-border/60 bg-card/95 px-4 py-3 backdrop-blur lg:hidden">
        <Logo />
        <div className="flex items-center gap-2">
          <DelightToggle />
          <ThemeToggle />
          <Sheet open={open} onOpenChange={setOpen}>
          <SheetTrigger asChild>
            <Button variant="outline" size="icon" className="rounded-xl" aria-label="Open menu">
              <Menu className="h-5 w-5" />
            </Button>
          </SheetTrigger>
          <SheetContent side="left" className="w-72 max-w-[calc(100vw-2rem)] overflow-y-auto p-4">
            <SheetTitle>
              <Logo size="md" />
            </SheetTitle>
            <div className="mt-6">{renderNav("mobile-nav")}</div>
            <Button variant="outline" className="mt-6 w-full rounded-2xl" onClick={doSignOut}>
              <LogOut className="mr-2 h-4 w-4" /> Sign out
            </Button>
          </SheetContent>
        </Sheet>
        </div>
      </header>

      <div className="mx-auto flex max-w-[1440px] gap-4 lg:p-4">
        {/* Desktop sidebar */}
        <aside className="sticky top-4 hidden h-[calc(100dvh-2rem)] w-60 shrink-0 flex-col rounded-3xl bg-card p-4 shadow-soft lg:flex xl:w-64">
          <div className="flex flex-col items-start gap-3 px-2 py-2">
            <Logo size="md" />
            <div className="flex items-center gap-2 self-end">
              <DelightToggle />
              <ThemeToggle />
            </div>
          </div>
          <div className="mt-5 flex-1 overflow-y-auto pr-1">{renderNav("desktop-nav")}</div>
          {nav?.some((n) => n.to === "/order") && (<div className="mt-4 rounded-2xl bg-gradient-brand p-4 text-primary-foreground">
            <p className="font-display text-sm font-bold">Hungry?</p>
            <p className="mt-0.5 text-xs opacity-85">Fresh meals from your outlet.</p>
            <Button asChild size="sm" variant="secondary" className="mt-3 w-full rounded-xl">
              <Link to="/order">Order now</Link>
            </Button>
          </div>)}
          <Button variant="ghost" className="mt-2 rounded-2xl text-muted-foreground" onClick={doSignOut}>
            <LogOut className="mr-2 h-4 w-4" /> Sign out
          </Button>
        </aside>

        <main className="app-content min-w-0 flex-1 px-4 py-6 sm:px-6 lg:px-2 lg:py-2">
          {showHeader && (
            <div className="mb-6 flex flex-wrap items-center justify-between gap-3 rounded-3xl bg-card px-5 py-4 shadow-soft sm:px-6">
              <div className="min-w-0">
                <h1 className="font-display text-xl font-bold tracking-tight sm:text-2xl">{title}</h1>
                {subtitle && <p className="mt-0.5 text-sm text-muted-foreground">{subtitle}</p>}
              </div>
            </div>
          )}
          {children}
        </main>
      </div>
    </div>
  );
}

export { cn };

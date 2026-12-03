import { useQuery } from "@tanstack/react-query";
import { createFileRoute, Outlet, redirect } from "@tanstack/react-router";
import {
  Building2,
  CalendarDays,
  Store,
  Coins,
  CreditCard,
  Gift,
  Home,
  Trophy,
  ReceiptText,
  Send,
  ShoppingBag,
  ArrowLeftRight,
  UserRound,
  Wallet,
  Sparkles,
} from "lucide-react";
import { getMyRoleWithRecovery as getMyRole } from "@/lib/role-access";
import { DashboardLoadError } from "@/components/dashboard-load-error";
import {
  canEnterCustomerArea,
  customerAreaRedirect,
  headquartersLink,
  outletConsoleLink,
} from "@/lib/role-nav";
import { AppShell, type NavItem, type NavSection } from "@/components/app-shell";

export const Route = createFileRoute("/_authenticated/_customer")({
  beforeLoad: async () => {
    const role = await getMyRole();
    if (!canEnterCustomerArea(role)) {
      throw redirect({ to: customerAreaRedirect(role) });
    }
  },
  component: CustomerLayout,
  errorComponent: DashboardLoadError,
});

const nav: NavItem[] = [
  { to: "/dashboard", label: "Home", icon: <Home className="h-4 w-4" />, exact: true },
  { to: "/order", label: "Order Food", icon: <ShoppingBag className="h-4 w-4" /> },
  { to: "/subscription", label: "Meal plans", icon: <CalendarDays className="h-4 w-4" /> },
  { to: "/wallet", label: "My wallet", icon: <Wallet className="h-4 w-4" /> },
  { to: "/credit", label: "Eat Now & Pay Later", icon: <CreditCard className="h-4 w-4" /> },
  { to: "/repayments", label: "Repayments", icon: <ReceiptText className="h-4 w-4" /> },
  { to: "/tokens", label: "My tokens", icon: <Coins className="h-4 w-4" /> },
  { to: "/transfer-tokens", label: "Transfer Tokens", icon: <Send className="h-4 w-4" /> },
  { to: "/refer", label: "Refer & Earn", icon: <Gift className="h-4 w-4" /> },
  { to: "/leaderboard", label: "Leaderboard", icon: <Trophy className="h-4 w-4" /> },
  { to: "/history", label: "History", icon: <ReceiptText className="h-4 w-4" /> },
  {
    to: "/transfer-outlet",
    label: "Transfer Outlet",
    icon: <ArrowLeftRight className="h-4 w-4" />,
  },
  { to: "/profile", label: "Profile & Support", icon: <UserRound className="h-4 w-4" /> },
];

const customerNavSections: NavSection[] = [
  {
    id: "core",
    label: "Core",
    description: "Your everyday essentials",
    icon: <Home className="size-4" />,
    tone: "core",
    items: nav.slice(0, 4),
  },
  {
    id: "credit",
    label: "Credit",
    description: "Borrow smart, stay on track",
    icon: <CreditCard className="size-4" />,
    tone: "credit",
    items: nav.slice(4, 6),
  },
  {
    id: "rewards",
    label: "Rewards",
    description: "Collect, share and shine",
    icon: <Sparkles className="size-4" />,
    tone: "rewards",
    items: nav.slice(6, 10),
  },
  {
    id: "account",
    label: "Account",
    description: "Your activity and support",
    icon: <UserRound className="size-4" />,
    tone: "account",
    items: nav.slice(10),
  },
];

function CustomerLayout() {
  const { data: role } = useQuery({ queryKey: ["my-role"], queryFn: () => getMyRole() });
  const hq = role ? headquartersLink(role) : null;
  const outlet = role ? outletConsoleLink(role) : null;

  const navList: NavItem[] = [
    ...nav,
    ...(outlet
      ? [{ to: outlet.to, label: outlet.label, icon: <Store className="h-4 w-4" /> }]
      : []),
    ...(hq ? [{ to: hq.to, label: hq.label, icon: <Building2 className="h-4 w-4" /> }] : []),
  ];
  const workspaceItems = navList.slice(nav.length);
  const navSections: NavSection[] = workspaceItems.length
    ? [
        ...customerNavSections,
        {
          id: "workspace",
          label: "Workspace",
          description: "Jump to your other console",
          icon: <Store className="size-4" />,
          tone: "workspace",
          items: workspaceItems,
        },
      ]
    : customerNavSections;

  return (
    <AppShell
      nav={navList}
      navSections={navSections}
      title="My Campus Delight"
      subtitle="Your outlet, meals, wallet and rewards in one place."
      showHeader={false}
    >
      <Outlet />
    </AppShell>
  );
}

export { nav as customerNav };

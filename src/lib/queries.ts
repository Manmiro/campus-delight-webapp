import { queryOptions } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";

export async function getUserId(): Promise<string> {
  const { data } = await supabase.auth.getUser();
  if (!data.user) throw new Error("Not signed in");
  return data.user.id;
}

function lagosToday(): string {
  return new Intl.DateTimeFormat("en-CA", { timeZone: "Africa/Lagos" }).format(new Date());
}

export const staffAssignmentQuery = queryOptions({
  queryKey: ["staff", "assignment"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("outlet_staff")
      .select("outlet_id, staff_role, outlet:outlets(id, name, code, location, status, price_edit_locked, manager_push_policy)")
      .eq("user_id", id)
      .limit(1)
      .maybeSingle();
    if (error) throw new Error(error.message);
    return data;
  },
});

export const outletOrdersQuery = (outletId: string) =>
  queryOptions({
    queryKey: ["outlet", outletId, "orders"],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("orders")
        .select("*, order_items(*), customer:profiles(full_name, customer_code)")
        .eq("outlet_id", outletId)
        .order("created_at", { ascending: false })
        .limit(100);
      if (error) throw new Error(error.message);
      return data ?? [];
    },
  });

export const outletCustomersQuery = (outletId: string) =>
  queryOptions({
    queryKey: ["outlet", outletId, "customers"],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("profiles")
        .select("id, full_name, email, phone, customer_code, verification_status, is_active, created_at, wallets(balance_kobo), token_accounts(available_tokens, locked_tokens)")
        .eq("outlet_id", outletId)
        .order("created_at", { ascending: false })
        .limit(200);
      if (error) throw new Error(error.message);
      return data ?? [];
    },
  });

export const profileQuery = queryOptions({
  queryKey: ["me", "profile"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase.from("profiles").select("*, outlet:outlets(name, delivery_fee_kobo)").eq("id", id).single();
    if (error) throw new Error(error.message);
    return data;
  },
});

export const walletQuery = queryOptions({
  queryKey: ["me", "wallet"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase.from("wallets").select("balance_kobo").eq("customer_id", id).single();
    if (error) throw new Error(error.message);
    return data;
  },
});

export const tokenAccountQuery = queryOptions({
  queryKey: ["me", "tokens"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase.from("token_accounts").select("available_tokens, locked_tokens").eq("customer_id", id).single();
    if (error) throw new Error(error.message);
    return data;
  },
});

export const subscriptionsQuery = queryOptions({
  queryKey: ["me", "subscriptions"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("subscriptions")
      .select("*").eq("customer_id", id)
      .order("created_at", { ascending: false })
      .limit(20);
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const todayEntitlementsQuery = queryOptions({
  queryKey: ["me", "entitlements", lagosToday()],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("meal_entitlements")
      .select("id, subscription_id, allowance, redeemed, service_date").eq("customer_id", id)
      .eq("service_date", lagosToday());
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const creditQuery = queryOptions({
  queryKey: ["me", "credit"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase.from("customer_credit").select("*").eq("customer_id", id).maybeSingle();
    if (error) throw new Error(error.message);
    return data;
  },
});

export const loansQuery = queryOptions({
  queryKey: ["me", "loans"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("loans")
      .select("*").eq("customer_id", id)
      .order("created_at", { ascending: false })
      .limit(20);
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const loanRestrictionsQuery = queryOptions({
  queryKey: ["me", "loan-restrictions"],
  refetchInterval: 60_000,
  queryFn: async () => {
    const { data, error } = await supabase.rpc("customer_loan_restrictions");
    if (error) throw new Error(error.message);
    if (!data || typeof data !== "object" || Array.isArray(data)) throw new Error("Could not check loan restrictions");
    return { hasOverdue: data["hasOverdue"] === true, orderingLocked: data["orderingLocked"] === true, transfersFrozen: data["transfersFrozen"] === true };
  },
});

export const ordersQuery = queryOptions({
  queryKey: ["me", "orders"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("orders")
      .select("*, order_items(*)").eq("customer_id", id)
      .order("created_at", { ascending: false })
      .limit(30);
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const notificationsQuery = queryOptions({
  queryKey: ["me", "notifications"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("notifications")
      .select("*").eq("customer_id", id)
      .order("created_at", { ascending: false })
      .limit(20);
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const walletLedgerQuery = queryOptions({
  queryKey: ["me", "wallet-ledger"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("wallet_ledger")
      .select("*").eq("customer_id", id)
      .order("created_at", { ascending: false })
      .limit(50);
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const tokenLedgerQuery = queryOptions({
  queryKey: ["me", "token-ledger"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("token_ledger")
      .select("*").eq("customer_id", id)
      .order("created_at", { ascending: false })
      .limit(50);
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const tokenTransfersQuery = queryOptions({
  queryKey: ["me", "token-transfers"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("token_transfers")
      .select("*, sender:profiles!token_transfers_sender_id_fkey(full_name, customer_code), recipient:profiles!token_transfers_recipient_id_fkey(full_name, customer_code)")
      .or(`sender_id.eq.${id},recipient_id.eq.${id}`)
      .order("created_at", { ascending: false })
      .limit(50);
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const referralsQuery = queryOptions({
  queryKey: ["me", "referrals"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("referrals")
      .select("*, referred:profiles!referrals_referred_id_fkey(full_name, customer_code)").eq("referrer_id", id)
      .order("created_at", { ascending: false });
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const transferApplicationsQuery = queryOptions({
  queryKey: ["me", "transfer-applications"],
  queryFn: async () => {
    const id = await getUserId();
    const { data, error } = await supabase
      .from("outlet_transfer_applications")
      .select("*, from_outlet:outlets!outlet_transfer_applications_from_outlet_id_fkey(name), to_outlet:outlets!outlet_transfer_applications_to_outlet_id_fkey(name)").eq("customer_id", id)
      .order("created_at", { ascending: false });
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const myMenuQuery = (outletId: string) =>
  queryOptions({
    queryKey: ["menu", outletId],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("menu_items")
        .select("*")
        .eq("outlet_id", outletId)
        .order("price_kobo", { ascending: false })
        .order("name");
      if (error) throw new Error(error.message);
      return withMenuPhotoUrls(data ?? []);
    },
  });

export const outletDeliveryQuery = (outletId: string) => queryOptions({
  queryKey: ["delivery-fee", outletId],
  queryFn: async () => {
    if (!outletId) return null;
      const { data, error } = await supabase.from("outlets").select("delivery_fee_kobo, meal_cap_kobo, loan_rate_7d_pct, loan_rate_14d_pct, loan_rate_30d_pct").eq("id", outletId).single();
    if (error) throw new Error(error.message);
    return data;
  },
});

export const myPlanPricesQuery = (outletId: string) =>
  queryOptions({
    queryKey: ["plan-prices", outletId],
    queryFn: async () => {
      const { data, error } = await supabase
        .from("outlet_plan_prices")
        .select("*")
        .eq("outlet_id", outletId)
        .order("plan")
        .order("price_kobo");
      if (error) throw new Error(error.message);
      return data ?? [];
    },
  });

export const repaymentsQuery = queryOptions({
  queryKey: ["me", "repayments"],
  queryFn: async () => {
    const { data, error } = await supabase
      .from("loan_repayments")
      .select("*")
      .order("created_at", { ascending: false })
      .limit(50);
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

export const creditHistoryQuery = queryOptions({
  queryKey: ["me", "credit-history"],
  queryFn: async () => {
    const { data, error } = await supabase
      .from("credit_limit_history")
      .select("*")
      .order("created_at", { ascending: false })
      .limit(20);
    if (error) throw new Error(error.message);
    return data ?? [];
  },
});

/** Resolves stored dish-photo paths (private menu-images bucket) to short-lived viewable URLs. */
async function withMenuPhotoUrls<T extends { image_url: string | null }>(items: T[]): Promise<(T & { photo_url: string | null })[]> {
  const paths = items.map((i) => i.image_url).filter((u): u is string => !!u && !/^https?:/.test(u));
  const signed = new Map<string, string>();
  if (paths.length) {
    const { data } = await supabase.storage.from("menu-images").createSignedUrls(paths, 60 * 60 * 6);
    for (const row of data ?? []) if (row.path && row.signedUrl) signed.set(row.path, row.signedUrl);
  }
  return items.map((i) => ({ ...i, photo_url: i.image_url ? (/^https?:/.test(i.image_url) ? i.image_url : signed.get(i.image_url) ?? null) : null }));
}

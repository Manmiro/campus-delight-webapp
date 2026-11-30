// @vitest-environment node
import { PGlite } from "@electric-sql/pglite";
import { readFileSync } from "node:fs";
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";

const db = new PGlite();
const otherOutlet = "00000000-0000-0000-0000-000000000005";
const customer = "00000000-0000-0000-0000-000000000001";
const outlet = "00000000-0000-0000-0000-000000000002";
const subscription = "00000000-0000-0000-0000-000000000003";
const menu = "00000000-0000-0000-0000-000000000004";
const hq = "00000000-0000-0000-0000-000000000099";
const sql = (name: string) => readFileSync(`drizzle/migrations/${name}`, "utf8");
const extract = (source: string, name: string) => {
  const start = source.toLowerCase().indexOf(`create or replace function public.${name}(`);
  return source.slice(
    start,
    source.indexOf("$$;", source.toLowerCase().indexOf("as $$", start)) + 3,
  );
};
beforeAll(async () => {
  await db.exec(`CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role;
    CREATE SCHEMA auth;
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql AS $$ SELECT nullif(current_setting('test.uid',true),'')::uuid $$;
    CREATE FUNCTION require_active_user() RETURNS void LANGUAGE sql AS $$ SELECT $$;
    CREATE FUNCTION is_central_admin() RETURNS boolean LANGUAGE sql AS $$ SELECT auth.uid()='${hq}'::uuid $$;
    CREATE FUNCTION is_outlet_staff(uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT false $$;
    CREATE FUNCTION is_outlet_manager(uuid) RETURNS boolean LANGUAGE sql AS $$ SELECT false $$;
    CREATE FUNCTION unlock_referral_reward(uuid) RETURNS void LANGUAGE sql AS $$ SELECT $$;
    CREATE TABLE outlets(id uuid PRIMARY KEY, name text, code text UNIQUE, location text, address text, contact_phone text, contact_email text, status text DEFAULT 'active');
    GRANT SELECT ON outlets TO authenticated;
    GRANT UPDATE(contact_phone,contact_email,address) ON outlets TO authenticated;
    CREATE TABLE profiles(id uuid PRIMARY KEY, outlet_id uuid, created_at timestamptz DEFAULT now()-interval '2 days', verification_status text DEFAULT 'verified');
    CREATE TABLE wallets(customer_id uuid PRIMARY KEY, balance_kobo bigint NOT NULL CHECK(balance_kobo>=0), updated_at timestamptz);
    CREATE TABLE wallet_ledger(id uuid DEFAULT gen_random_uuid(), customer_id uuid, tx_type text, amount_kobo bigint, balance_after_kobo bigint, reference text UNIQUE, description text, related_order_id uuid);
    CREATE TABLE subscriptions(id uuid PRIMARY KEY, customer_id uuid, outlet_id uuid, status text);
    CREATE TABLE meal_entitlements(id uuid PRIMARY KEY DEFAULT gen_random_uuid(), subscription_id uuid, customer_id uuid, service_date date, allowance integer DEFAULT 2, redeemed integer DEFAULT 0 CHECK(redeemed>=0 AND redeemed<=allowance));
    CREATE TABLE menu_items(id uuid PRIMARY KEY, outlet_id uuid, name text, price_kobo bigint, is_available boolean DEFAULT true, is_credit_eligible boolean DEFAULT true);
    CREATE TABLE orders(id uuid PRIMARY KEY, customer_id uuid, outlet_id uuid, payment_method text, total_kobo bigint, tokens_used bigint, subscription_id uuid, loan_id uuid, status text, reference text UNIQUE, created_at timestamptz DEFAULT now());
    CREATE TABLE order_items(order_id uuid REFERENCES orders(id), menu_item_id uuid, item_name text, unit_price_kobo bigint, quantity integer);
    CREATE TABLE notifications(customer_id uuid,title text,body text);
    CREATE TABLE audit_logs(actor_id uuid,action text,entity text,entity_id text,details jsonb);
    CREATE TABLE token_accounts(customer_id uuid PRIMARY KEY,available_tokens bigint,locked_tokens bigint,updated_at timestamptz);
    CREATE TABLE token_ledger(customer_id uuid,tx_type text,amount bigint,to_available bigint,available_after bigint,locked_after bigint,reference text,description text);
    CREATE TABLE loans(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),customer_id uuid,outlet_id uuid,principal_kobo bigint,charge_kobo bigint,total_due_kobo bigint,term_days integer,due_at timestamptz,status text,item_summary text);
    CREATE TABLE customer_credit(customer_id uuid PRIMARY KEY,credit_limit_kobo bigint DEFAULT 5000000,outstanding_kobo bigint DEFAULT 0,updated_at timestamptz);`);
  await db.exec(sql("0022_delivery_pickup_checkout.sql"));
  await db.exec(extract(sql("0007_order_fulfillment_rpcs_and_grants.sql"), "apply_wallet_refund"));
  await db.exec(extract(sql("0009_paystack_card_checkout.sql"), "cancel_order"));
  await db.exec(
    `CREATE TABLE loan_restriction_exceptions(loan_id uuid PRIMARY KEY,ordering_restored boolean DEFAULT false);`,
  );
  await db.exec(
    extract(sql("0040_hq_overdue_restriction_exceptions.sql"), "enforce_overdue_order_lock"),
  );
  await db.exec(
    "CREATE TRIGGER enforce_overdue_order_lock BEFORE INSERT ON orders FOR EACH ROW EXECUTE FUNCTION enforce_overdue_order_lock()",
  );
  await db.exec(readFileSync("drizzle/proposed/meal_plan_caps.sql", "utf8"));
  await db.exec(sql("0056_outlet_pay_later_rates.sql"));
}, 30000);
afterAll(async () => db.close());
beforeEach(async () => {
  await db.exec(`TRUNCATE outlets,profiles,wallets,wallet_ledger,subscriptions,meal_entitlements,menu_items,orders,order_items,notifications,audit_logs,token_accounts,token_ledger,loans,customer_credit CASCADE;
    SELECT set_config('test.uid','${customer}',false);
    INSERT INTO outlets(id,name,code) VALUES('${outlet}','Campus A','A'),('${otherOutlet}','Campus B','B');
    INSERT INTO profiles(id,outlet_id) VALUES('${customer}','${outlet}');
    INSERT INTO wallets VALUES('${customer}',500000,now());
    INSERT INTO token_accounts VALUES('${customer}',5000,0,now());
    INSERT INTO menu_items(id,outlet_id,name,price_kobo) VALUES('${menu}','${outlet}','Rice',100001);`);
});
const identity = (id: string) => db.query("SELECT set_config('test.uid',$1,false)", [id]);
const update = (id: string, patch: Record<string, unknown>) => db.query("SELECT admin_update_outlet_details($1,$2)", [id, patch]);
const checkout = (term: number, rate: number | null, fulfillment = "pickup") => db.query<{ result: Record<string, unknown> }>(
  "SELECT place_order_with_rate_quote($1,'food_credit',$2,$3,60000,NULL,$4,NULL,$5) result",
  [[{ menu_item_id: menu, quantity: 1 }], fulfillment, "Hostel A room 5", term, rate]);
const loan = async () => (await db.query("SELECT principal_kobo,charge_kobo,total_due_kobo FROM loans")).rows[0];

describe("outlet-specific Pay Later enforcement", () => {
  it("starts every outlet at the existing 15/25/50 defaults", async () => {
    expect((await db.query("SELECT loan_rate_7d_pct,loan_rate_14d_pct,loan_rate_30d_pct FROM outlets")).rows).toEqual([
      { loan_rate_7d_pct: 15, loan_rate_14d_pct: 25, loan_rate_30d_pct: 50 },
      { loan_rate_7d_pct: 15, loan_rate_14d_pct: 25, loan_rate_30d_pct: 50 },
    ]);
  });
  it.each([[7, 9], [14, 18], [30, 37]])("charges the configured %i-day rate %i with kobo rounding", async (term, rate) => {
    await identity(hq);
    await update(outlet, { [`loan_rate_${term}d_pct`]: rate });
    await identity(customer);
    const result = (await checkout(term, rate)).rows[0]?.result;
    const charge = Math.ceil(100001 * rate / 100);
    expect(await loan()).toEqual({ principal_kobo: 100001, charge_kobo: charge, total_due_kobo: 100001 + charge });
    expect(result).toMatchObject({ loan_rate_pct: rate, loan_charge_kobo: charge, loan_total_due_kobo: 100001 + charge });
  });
  it("leaves other outlets' rates unchanged", async () => {
    await identity(hq); await update(outlet, { loan_rate_7d_pct: 9 });
    expect((await db.query("SELECT loan_rate_7d_pct FROM outlets WHERE id=$1", [otherOutlet])).rows[0]).toEqual({ loan_rate_7d_pct: 15 });
  });
  it("includes delivery in the principal and interest", async () => {
    await checkout(7, 15, "delivery");
    expect(await loan()).toEqual({ principal_kobo: 160001, charge_kobo: 24001, total_due_kobo: 184002 });
  });
  it.each([0,100])("accepts the rate boundary %i", async rate => {
    await identity(hq); await update(outlet, { loan_rate_7d_pct: rate }); await identity(customer);
    await checkout(7, rate);
    expect(await loan()).toMatchObject({ charge_kobo: rate === 0 ? 0 : 100001 });
  });
  it.each([null, -1, 101, 1.5, "15"])('rejects invalid HQ rate %s without changing the outlet', async rate => {
    await identity(hq);
    await expect(update(outlet, { loan_rate_7d_pct: rate })).rejects.toThrow("whole Pay Later rate");
    expect((await db.query("SELECT loan_rate_7d_pct FROM outlets WHERE id=$1",[outlet])).rows[0]).toEqual({loan_rate_7d_pct:15});
  });
  it.each([customer, ""])("denies non-HQ and signed-out rate changes", async id => {
    await identity(id);
    await expect(update(outlet, { loan_rate_7d_pct: 9 })).rejects.toThrow("central administrators only");
    await expect(db.exec("UPDATE outlets SET loan_rate_7d_pct=9")).rejects.toThrow("central administrators only");
  });
  it("audits previous and new rate values with the HQ actor", async () => {
    await identity(hq); await update(outlet, { loan_rate_7d_pct: 9, loan_rate_14d_pct: 18, loan_rate_30d_pct: 37 });
    expect((await db.query("SELECT actor_id,entity_id,details FROM audit_logs WHERE action='set_pay_later_rates'")).rows[0]).toEqual({
      actor_id:hq,entity_id:outlet,details:{previous_rates:{7:15,14:25,30:50},new_rates:{7:9,14:18,30:37}}
    });
  });
  it("never reprices an existing loan", async () => {
    await checkout(7,15); const oldLoan=await loan();
    await identity(hq); await update(outlet,{loan_rate_7d_pct:9});
    expect(await loan()).toEqual(oldLoan);
  });
  it.each([null, 9])("rejects a missing or stale quote %s before creating debt", async rate => {
    await expect(checkout(7,rate)).rejects.toThrow("Pay Later rate changed");
    expect((await db.query("SELECT count(*)::int n FROM loans")).rows[0]).toEqual({n:0});
    expect((await db.query("SELECT count(*)::int n FROM orders")).rows[0]).toEqual({n:0});
  });
  it("legacy checkout also uses the outlet's configured rate", async () => {
    await identity(hq); await update(outlet,{loan_rate_7d_pct:9}); await identity(customer);
    await db.query("SELECT place_order($1,'food_credit',NULL,7)",[[{menu_item_id:menu,quantity:1}]]);
    expect(await loan()).toMatchObject({charge_kobo:9001,total_due_kobo:109002});
  });
  it("does not allow anonymous quoted checkout", async () => {
    expect((await db.query("SELECT has_function_privilege('anon','public.place_order_with_rate_quote(jsonb,text,text,text,bigint,uuid,integer,bigint,integer)','EXECUTE') allowed")).rows[0]).toEqual({allowed:false});
  });
});

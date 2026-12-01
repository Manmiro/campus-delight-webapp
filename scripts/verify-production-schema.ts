import postgres from "postgres";

const url = process.env.PRODUCTION_DATABASE_URL;
if (!url) throw new Error("PRODUCTION_DATABASE_URL is missing");

const sql = postgres(url, { max: 1, ssl: "require" });

try {
  const columns = await sql`
    select column_name
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'outlets'
      and column_name in (
        'loan_rate_7d_pct',
        'loan_rate_14d_pct',
        'loan_rate_30d_pct'
      )
  `;

  const functions = await sql`
    select to_regprocedure(
      'public.place_order_with_rate_quote(jsonb,text,text,text,bigint,uuid,integer,bigint,integer)'
    ) as routine
  `;

  if (columns.length !== 3 || !functions[0]?.routine) {
    throw new Error(
      `Production schema verification failed: ${columns.length}/3 rate columns and rate-quote function=${Boolean(functions[0]?.routine)}`,
    );
  }

  console.log("Production schema verified: outlet rates and rate-quote checkout function exist.");
} finally {
  await sql.end();
}

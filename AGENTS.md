<!-- LOVABLE:BEGIN -->
> [!IMPORTANT]
> This project is connected to [Lovable](https://lovable.dev). Avoid rewriting
> published git history — force pushing, or rebasing/amending/squashing commits
> that are already pushed — as it rewrites history on Lovable's side and the
> user will likely lose their project history.
>
> Commits you push to the connected branch sync back to Lovable and show up in
> the editor, so keep the branch in a working state.
<!-- LOVABLE:END -->

- Keep customer sign-in credential validation and confirmed-email checks in `src/lib/auth-rules.ts` with focused tests so the account-entry rules stay consistent.
- Allocate profile customer/referral codes in a database trigger with serialized collision checks and format constraints; every creation path uses it and manager reassignment preserves codes.
- Keep shared dashboard sizing and navigation in AppShell and shared summary components; constrain text tracks and scroll wide tables locally so every role works on small screens.
- Keep Paystack network and privileged settlement helpers in `*.server.ts`, dynamically loaded inside server-function handlers; use atomic, service-only settlement so redirects and retries cannot double-credit. Preserve historical payment settlement when retiring a checkout method.
- Keep Privacy and Terms as separate public routes with a shared legal-page layout; unfinished policy drafts must be visibly distinguished from approved effective policies.
- Deliver verification SMS through a dynamically imported server-only helper; issue codes through a service-only RPC, bind them to the profile phone, never disclose codes to browsers, and persist failed attempts by returning false rather than raising after an update.
- Transaction receipts use app-owned React Email templates and synchronous managed delivery from authorized feature handlers after successful mutations; derive recipients and receipt facts from committed records; every keyed send is claimed in the service-only `email_send_claims` table before delivery (released on failure) because the email provider has no idempotency. Never create email queues or browser-controlled send endpoints.

- Keep all six authentication email actions on the scaffolded managed handler and share an app-owned React Email layout so branding stays consistent without altering secure callback semantics.
- Fulfillment checkout uses an atomic database RPC that snapshots outlet delivery fees, validates the quoted fee and charges the chosen account; subscription meals charge delivery to the wallet with cancellation refunds. Outlet fee edits use an audited manager-scoped RPC to prevent cross-outlet changes.
- Scheduled jobs are TanStack routes under src/routes/api/public/jobs/ guarded by authenticateCronRequest; per-day sends are claimed in a service-only table before emailing so retries never double-send.
- Personal ("me") queries filter explicitly by the signed-in user id, because staff and headquarters RLS can expose many rows and break single-row reads.
- Unapproved database changes live in `drizzle/proposed/` (outside the migration journal) so the migrator never applies them before the business signs off; tests may load them from there.
- Loan restriction exceptions are per-loan and changed only through an audited HQ-authenticated RPC; customer notices use the same database restriction query so UI and enforcement agree. Exceptions never waive debt or permit new overdue credit.
- Consolidate overdue processing and warning delivery with the existing loan reminder job; derive enforcement directly from due timestamps so scheduling delay cannot bypass restrictions.
- Keep long-lived caching limited to the shared public outlet directory; prime customer queries in parallel route loaders without extending financial freshness, and retain server validation and mutation invalidation for prices, balances and restrictions.
- Carry the landing outlet snapshot and timestamp in loader data to keep SSR and hydration consistent; optional directory failures preserve cached data instead of throwing to the page boundary.
- Trust same-site server-function requests only between the exact custom-domain pair, retaining same-origin preview access and rejecting other subdomains; let Start serialize RPC errors instead of returning HTML.
- Serve existing imagery as compressed CDN asset pointers and self-host variable brand fonts; preserve original media and automatic route splitting, and keep unused chart/carousel wrappers outside the imported graph.
- Keep the hero dining pass in a focused presentation component using existing private-photo resolution and gender-based defaults; share ID copying and optional haptics with wallet cards through FoodieIdBadge so only the committed customer code is copied without changing identity or account rules.
- Restore sessions with `supabase.auth.getSession()` (landing, /auth, and the `_authenticated` gate) so the Android app keeps students signed in across launches and slow networks; the installed app skips the landing page for signed-in users.
- Dish photos live in the private `menu-images` bucket under `<outlet_id>/` (public buckets are blocked by workspace policy); `menu_items.image_url` stores the path and menu queries resolve signed URLs. Menus sort by price, highest first.

- Per-outlet loan rates have a dedicated HQ credit-page panel using the shared outlet query and rate-only patches through the audited HQ outlet RPC; outlet-detail edits omit rates to avoid overwriting independent changes. Quoted checkout locks the outlet, rejects stale rates and returns committed loan totals so quotes and receipts match enforcement while existing loans stay unchanged.

- Dashboard role reads use bounded transport-only recovery and a shared route error screen; never retry mutations or substitute cached privileges when access checks fail.

- Vite config picks the Vercel nitro preset only when VERCEL is set and otherwise uses @lovable.dev/vite-tanstack-config, because Lovable publishing requires dist/ output.
- HQ account deletion goes through the audited `admin_erase_account` RPC: unused accounts are hard-deleted, accounts with money history are anonymised ("Deleted user", sign-in erased and banned) so append-only ledgers stay intact.

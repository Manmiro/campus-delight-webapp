# Campus Delight Webapp

I'm building a web app for a special kind of restaurant called Campus Delight. Keep the canvas until I provide you with the product requirement document.

Campus Delight is a TanStack Start application backed by Supabase and deployed on Vercel.

## Authentication configuration

Keep Auth CAPTCHA protection disabled in the hosted Supabase project's Authentication settings. Sign-in and sign-up submit directly to Supabase; email confirmation and account validation still apply. The local configuration also disables CAPTCHA. Hosted settings must be updated separately before deploying this version.

Feed Someone looks up a complete Foodie ID immediately and uses Paystack for checkout.
Its database changes await business approval in `drizzle/proposed/feed_someone.sql`.
See [gifting rollout notes](drizzle/proposed/feed_someone.md) before enabling checkout.

## Telegram kitchen alerts

Set `TELEGRAM_BOT_TOKEN`, `TELEGRAM_BOT_USERNAME`, and a long random `TELEGRAM_WEBHOOK_SECRET` in the server environment, then apply the Telegram migration. Configure the bot webhook once after deployment:

```sh
curl -X POST "https://api.telegram.org/bot$TELEGRAM_BOT_TOKEN/setWebhook" \
  -d "url=https://campusdelight.net/api/public/telegram/webhook" \
  -d "secret_token=$TELEGRAM_WEBHOOK_SECRET"
```

Managers and headquarters can then use the Telegram cards on their dashboards. `Connect my Telegram` opens a private bot chat, while `Add to kitchen group` opens Telegram's group-add flow. The bot replies to `/start` and only accepts short-lived links issued by an authorized dashboard user.

## Telegram kitchen alerts

Set `TELEGRAM_BOT_TOKEN`, `TELEGRAM_BOT_USERNAME`, and a long random `TELEGRAM_WEBHOOK_SECRET` in the server environment, then apply `drizzle/migrations/0055_telegram_order_alerts.sql`. Configure the bot webhook once after deployment:

```sh
curl -X POST "https://api.telegram.org/bot$TELEGRAM_BOT_TOKEN/setWebhook" \
  -d "url=https://campusdelight.net/api/public/telegram/webhook" \
  -d "secret_token=$TELEGRAM_WEBHOOK_SECRET"
```

Managers and headquarters can then use the Telegram cards on their dashboards. `Connect my Telegram` opens a private bot chat, while `Add to kitchen group` opens Telegram's group-add flow. The bot replies to `/start` and only accepts short-lived links issued by an authorized dashboard user.

**Live app**: https://campusdelight.net

## Build with Lovable

Continue developing this project from the GitHub repository and deploy through Vercel.

## Runtime ownership

Vercel serves the application, Supabase provides Auth and the production database, Pingram delivers app-owned email, and Termii delivers transactional phone verification SMS. Supabase Auth's Send Email Hook must target `https://campusdelight.net/api/auth/send-email`; copy the generated `v1,whsec_...` hook secret to Vercel as `SEND_EMAIL_HOOK_SECRET`. Keep `PINGRAM_API_KEY`, `TERMII_API_KEY`, `TERMII_BASE_URL`, `TERMII_SENDER_ID`, `CRON_SECRET`, `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` in Vercel server-side environment variables only.

For Termii, use the account-specific base URL shown in the Termii dashboard, an approved Sender ID, and the `dnd` channel for OTPs. Termii must enable DND delivery on the account before production use. The app continues to generate and verify five-digit codes in the service-only Supabase flow; Termii is the SMS transport and never receives a code from the browser.

Database changes belong in reviewed SQL migrations and are applied by the production GitHub Actions workflow. The `verify:no-lovable-runtime` check prevents Lovable-managed runtime, build, or credential references from being reintroduced.

- **Ship faster**: describe what you want to build and Lovable handles the code.
- **Stay in sync**: every change made in Lovable is committed straight to this repository.
- **Full ownership**: this code is yours. Push to `main` on GitHub and your changes sync back into Lovable, ready for your next prompt.

## Development

Prefer working locally? You need Node.js and npm — [install with nvm](https://github.com/nvm-sh/nvm#installing-and-updating).

```sh
git clone <this-repository-url>
cd <repository-name>
npm i
npm run dev
```

SET local check_function_bodies = off;

CREATE EXTENSION "pg_cron";

CREATE EXTENSION "pg_net" SCHEMA "public";

CREATE TABLE "public"."audit_logs" (
  "id"         uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "actor_id"   uuid,
  "action"     text                     NOT NULL,
  "entity"     text                     NOT NULL,
  "entity_id"  text,
  "details"    jsonb,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "audit_logs_pkey" PRIMARY KEY (id)
);

ALTER TABLE "public"."audit_logs"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."credit_limit_history" (
  "id"                  uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"         uuid                     NOT NULL,
  "previous_limit_kobo" bigint                   NOT NULL,
  "new_limit_kobo"      bigint                   NOT NULL,
  "adjustment_type"     text                     NOT NULL,
  "trigger_loan_id"     uuid,
  "notes"               text,
  "created_at"          timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "credit_limit_history_adjustment_type_check" CHECK ((adjustment_type = ANY (ARRAY['timely_double'::text, 'untimely_reduce'::text, 'manual'::text, 'initial'::text]))),
  CONSTRAINT "credit_limit_history_pkey" PRIMARY KEY (id)
);

ALTER TABLE "public"."credit_limit_history"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."customer_credit" (
  "customer_id"       uuid                     NOT NULL,
  "credit_limit_kobo" bigint                   NOT NULL DEFAULT 210000,
  "outstanding_kobo"  bigint                   NOT NULL DEFAULT 0,
  "updated_at"        timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "customer_credit_credit_limit_kobo_check" CHECK ((credit_limit_kobo >= 0)),
  CONSTRAINT "customer_credit_outstanding_kobo_check" CHECK ((outstanding_kobo >= 0)),
  CONSTRAINT "customer_credit_pkey" PRIMARY KEY (customer_id)
);

ALTER TABLE "public"."customer_credit"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."daily_checkins" (
  "id"           uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"  uuid                     NOT NULL,
  "checkin_date" date                     NOT NULL,
  "streak"       integer                  NOT NULL,
  "spin_tokens"  integer                  NOT NULL,
  "bonus_tokens" integer                  NOT NULL DEFAULT 0,
  "created_at"   timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "daily_checkins_bonus_tokens_check" CHECK ((bonus_tokens >= 0)),
  CONSTRAINT "daily_checkins_customer_id_checkin_date_key" UNIQUE (customer_id, checkin_date),
  CONSTRAINT "daily_checkins_pkey" PRIMARY KEY (id),
  CONSTRAINT "daily_checkins_spin_tokens_check" CHECK (((spin_tokens >= 1) AND (spin_tokens <= 20))),
  CONSTRAINT "daily_checkins_streak_check" CHECK ((streak >= 1))
);

ALTER TABLE "public"."daily_checkins"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."dashboard_message_reads" (
  "message_id" uuid                     NOT NULL,
  "user_id"    uuid                     NOT NULL,
  "read_at"    timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "dashboard_message_reads_pkey" PRIMARY KEY (message_id, user_id)
);

ALTER TABLE "public"."dashboard_message_reads"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."dashboard_messages" (
  "id"                      uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "sender_id"               uuid                     NOT NULL,
  "sender_outlet_id"        uuid,
  "recipient_scope"         text                     NOT NULL,
  "target_outlet_id"        uuid,
  "subject"                 text                     NOT NULL,
  "body"                    text                     NOT NULL,
  "attachment_path"         text,
  "attachment_name"         text,
  "attachment_size"         bigint,
  "attachment_content_type" text,
  "created_at"              timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "dashboard_messages_attachment_check"
    CHECK ((((attachment_path IS NULL) AND (attachment_name IS NULL) AND (attachment_size IS NULL) AND (attachment_content_type IS NULL)) OR ((attachment_path IS
    NOT NULL) AND (attachment_name IS NOT NULL) AND ((attachment_size >= 1) AND (attachment_size <= 1048576)) AND (attachment_content_type IS NOT NULL)))),
  CONSTRAINT "dashboard_messages_body_check" CHECK (((length(btrim(body)) >= 1) AND (length(btrim(body)) <= 5000))),
  CONSTRAINT "dashboard_messages_pkey" PRIMARY KEY (id),
  CONSTRAINT "dashboard_messages_recipient_check"
    CHECK ((((recipient_scope = 'headquarters'::text) AND (target_outlet_id IS NULL)) OR ((recipient_scope = 'outlet'::text) AND (target_outlet_id IS
    NOT NULL)) OR ((recipient_scope = 'all_outlets'::text) AND (target_outlet_id IS NULL)))),
  CONSTRAINT "dashboard_messages_recipient_scope_check" CHECK ((recipient_scope = ANY (ARRAY['headquarters'::text, 'outlet'::text, 'all_outlets'::text]))),
  CONSTRAINT "dashboard_messages_subject_check" CHECK (((length(btrim(subject)) >= 1) AND (length(btrim(subject)) <= 160)))
);

ALTER TABLE "public"."dashboard_messages"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."email_send_claims" (
  "idempotency_key" text                     NOT NULL,
  "template_name"   text                     NOT NULL,
  "created_at"      timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "email_send_claims_idempotency_key_check" CHECK (((char_length(idempotency_key) >= 1) AND (char_length(idempotency_key) <= 300))),
  CONSTRAINT "email_send_claims_pkey" PRIMARY KEY (idempotency_key)
);

ALTER TABLE "public"."email_send_claims"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."gift_payments" (
  "reference"       text                     NOT NULL,
  "customer_id"     uuid                     NOT NULL,
  "outlet_id"       uuid                     NOT NULL,
  "kind"            text                     NOT NULL,
  "amount_kobo"     bigint                   NOT NULL,
  "sponsor_name"    text                     NOT NULL,
  "sponsor_email"   text                     NOT NULL,
  "note"            text                     NOT NULL DEFAULT ''::text,
  "selection"       jsonb                    NOT NULL,
  "status"          text                     NOT NULL DEFAULT 'pending'::text,
  "wallet_fallback" boolean                  NOT NULL DEFAULT false,
  "related_id"      uuid,
  "payload"         jsonb,
  "created_at"      timestamp with time zone NOT NULL DEFAULT now(),
  "verified_at"     timestamp with time zone,
  CONSTRAINT "gift_payments_amount_kobo_check" CHECK (((amount_kobo >= 10000) AND (amount_kobo <= 100000000))),
  CONSTRAINT "gift_payments_kind_check" CHECK ((kind = ANY (ARRAY['wallet'::text, 'plan'::text, 'meal'::text]))),
  CONSTRAINT "gift_payments_note_check" CHECK ((length(note) <= 500)),
  CONSTRAINT "gift_payments_pkey" PRIMARY KEY (reference),
  CONSTRAINT "gift_payments_reference_check" CHECK ((reference ~ '^CDG-[a-f0-9-]{36}$'::text)),
  CONSTRAINT "gift_payments_sponsor_email_check" CHECK (((length(sponsor_email) >= 3) AND (length(sponsor_email) <= 254))),
  CONSTRAINT "gift_payments_sponsor_name_check" CHECK (((length(sponsor_name) >= 1) AND (length(sponsor_name) <= 80))),
  CONSTRAINT "gift_payments_status_check" CHECK ((status = ANY (ARRAY['pending'::text, 'success'::text])))
);

ALTER TABLE "public"."gift_payments"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."loan_reminder_sends" (
  "loan_id"       uuid                     NOT NULL,
  "reminder_date" date                     NOT NULL,
  "days_left"     integer                  NOT NULL,
  "sent_at"       timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "loan_reminder_sends_days_left_check" CHECK (((days_left >= 0) AND (days_left <= 3))),
  CONSTRAINT "loan_reminder_sends_pkey" PRIMARY KEY (loan_id, reminder_date)
);

ALTER TABLE "public"."loan_reminder_sends"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."loan_repayments" (
  "id"          uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "loan_id"     uuid                     NOT NULL,
  "customer_id" uuid                     NOT NULL,
  "amount_kobo" bigint                   NOT NULL,
  "method"      text                     NOT NULL DEFAULT 'cash_wallet'::text,
  "status"      text                     NOT NULL DEFAULT 'successful'::text,
  "reference"   text                     NOT NULL,
  "created_at"  timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "loan_repayments_amount_kobo_check" CHECK ((amount_kobo > 0)),
  CONSTRAINT "loan_repayments_method_check" CHECK ((method = ANY (ARRAY['cash_wallet'::text, 'paystack'::text]))),
  CONSTRAINT "loan_repayments_pkey" PRIMARY KEY (id),
  CONSTRAINT "loan_repayments_reference_key" UNIQUE (reference),
  CONSTRAINT "loan_repayments_status_check" CHECK ((status = ANY (ARRAY['pending'::text, 'successful'::text, 'failed'::text])))
);

ALTER TABLE "public"."loan_repayments"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."loan_restriction_exceptions" (
  "loan_id"            uuid                     NOT NULL,
  "ordering_restored"  boolean                  NOT NULL DEFAULT false,
  "transfers_restored" boolean                  NOT NULL DEFAULT false,
  "reason"             text                     NOT NULL,
  "updated_by"         uuid                     NOT NULL,
  "updated_at"         timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "loan_restriction_exceptions_pkey" PRIMARY KEY (loan_id)
);

ALTER TABLE "public"."loan_restriction_exceptions"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."loans" (
  "id"             uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"    uuid                     NOT NULL,
  "outlet_id"      uuid                     NOT NULL,
  "principal_kobo" bigint                   NOT NULL,
  "charge_kobo"    bigint                   NOT NULL,
  "total_due_kobo" bigint                   NOT NULL,
  "overdue_kobo"   bigint                   NOT NULL DEFAULT 0,
  "term_days"      integer                  NOT NULL,
  "due_at"         timestamp with time zone NOT NULL,
  "status"         text                     NOT NULL DEFAULT 'active'::text,
  "item_summary"   text,
  "settled_at"     timestamp with time zone,
  "created_at"     timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "loans_pkey" PRIMARY KEY (id),
  CONSTRAINT "loans_principal_kobo_check" CHECK ((principal_kobo > 0)),
  CONSTRAINT "loans_status_check"
    CHECK
    ((status = ANY (ARRAY['active'::text, 'partially_repaid'::text, 'fully_repaid_on_time'::text, 'fully_repaid_late'::text, 'overdue'::text, 'under_dispute'::text,
    'written_off'::text, 'cancelled'::text]))),
  CONSTRAINT "loans_term_days_check" CHECK ((term_days = ANY (ARRAY[7, 14, 30])))
);

ALTER TABLE "public"."loans"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."manager_push_subscriptions" (
  "id"         uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "user_id"    uuid                     NOT NULL,
  "outlet_id"  uuid                     NOT NULL,
  "endpoint"   text                     NOT NULL,
  "p256dh"     text                     NOT NULL,
  "auth"       text                     NOT NULL,
  "enabled"    boolean                  NOT NULL DEFAULT true,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  "updated_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "manager_push_subscriptions_auth_check" CHECK (((length(auth) >= 16) AND (length(auth) <= 100))),
  CONSTRAINT "manager_push_subscriptions_endpoint_check" CHECK (((length(endpoint) >= 20) AND (length(endpoint) <= 2048))),
  CONSTRAINT "manager_push_subscriptions_p256dh_check" CHECK (((length(p256dh) >= 40) AND (length(p256dh) <= 200))),
  CONSTRAINT "manager_push_subscriptions_pkey" PRIMARY KEY (id),
  CONSTRAINT "manager_push_subscriptions_user_id_endpoint_key" UNIQUE (user_id, endpoint)
);

ALTER TABLE "public"."manager_push_subscriptions"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."meal_entitlements" (
  "id"              uuid    NOT NULL DEFAULT gen_random_uuid(),
  "subscription_id" uuid    NOT NULL,
  "customer_id"     uuid    NOT NULL,
  "service_date"    date    NOT NULL,
  "allowance"       integer NOT NULL,
  "redeemed"        integer NOT NULL DEFAULT 0,
  CONSTRAINT "meal_entitlements_allowance_check" CHECK ((allowance = ANY (ARRAY[1, 2, 3]))),
  CONSTRAINT "meal_entitlements_pkey" PRIMARY KEY (id),
  CONSTRAINT "meal_entitlements_redeemed_check" CHECK ((redeemed >= 0)),
  CONSTRAINT "meal_entitlements_subscription_id_service_date_key" UNIQUE (subscription_id, service_date)
);

ALTER TABLE "public"."meal_entitlements"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."menu_items" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "outlet_id"          uuid                     NOT NULL,
  "name"               text                     NOT NULL,
  "description"        text,
  "category"           text                     NOT NULL DEFAULT 'rice'::text,
  "price_kobo"         bigint                   NOT NULL,
  "is_available"       boolean                  NOT NULL DEFAULT true,
  "is_credit_eligible" boolean                  NOT NULL DEFAULT false,
  "image_url"          text,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "menu_items_category_check"
    CHECK ((category = ANY (ARRAY['meals'::text, 'rice'::text, 'pastries'::text, 'swallow'::text, 'drinks'::text, 'snacks'::text, 'sides'::text]))),
  CONSTRAINT "menu_items_outlet_id_name_key" UNIQUE (outlet_id, name),
  CONSTRAINT "menu_items_pkey" PRIMARY KEY (id),
  CONSTRAINT "menu_items_price_kobo_check" CHECK ((price_kobo >= 0))
);

ALTER TABLE "public"."menu_items"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."notifications" (
  "id"          uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id" uuid                     NOT NULL,
  "title"       text                     NOT NULL,
  "body"        text                     NOT NULL,
  "is_read"     boolean                  NOT NULL DEFAULT false,
  "created_at"  timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "notifications_pkey" PRIMARY KEY (id)
);

ALTER TABLE "public"."notifications"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."order_items" (
  "id"              uuid    NOT NULL DEFAULT gen_random_uuid(),
  "order_id"        uuid    NOT NULL,
  "menu_item_id"    uuid,
  "item_name"       text    NOT NULL,
  "unit_price_kobo" bigint  NOT NULL,
  "quantity"        integer NOT NULL,
  CONSTRAINT "order_items_pkey" PRIMARY KEY (id),
  CONSTRAINT "order_items_quantity_check" CHECK ((quantity > 0))
);

ALTER TABLE "public"."order_items"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."orders" (
  "id"                     uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"            uuid                     NOT NULL,
  "outlet_id"              uuid                     NOT NULL,
  "payment_method"         text                     NOT NULL,
  "total_kobo"             bigint                   NOT NULL,
  "tokens_used"            bigint,
  "subscription_id"        uuid,
  "loan_id"                uuid,
  "status"                 text                     NOT NULL DEFAULT 'pending'::text,
  "reference"              text                     NOT NULL,
  "created_at"             timestamp with time zone NOT NULL DEFAULT now(),
  "fulfilled_at"           timestamp with time zone,
  "fulfillment_method"     text                     NOT NULL DEFAULT 'pickup'::text,
  "delivery_fee_kobo"      bigint                   NOT NULL DEFAULT 0,
  "delivery_address"       text,
  "meal_cap_kobo"          bigint,
  "meal_plan_covered_kobo" bigint                   NOT NULL DEFAULT 0,
  "meal_copay_kobo"        bigint                   NOT NULL DEFAULT 0,
  CONSTRAINT "orders_delivery_fee_nonnegative" CHECK ((delivery_fee_kobo >= 0)),
  CONSTRAINT "orders_fulfillment_method_valid" CHECK ((fulfillment_method = ANY (ARRAY['delivery'::text, 'pickup'::text]))),
  CONSTRAINT "orders_meal_copay_kobo_check" CHECK ((meal_copay_kobo >= 0)),
  CONSTRAINT "orders_meal_plan_covered_kobo_check" CHECK ((meal_plan_covered_kobo >= 0)),
  CONSTRAINT "orders_payment_method_check"
    CHECK ((payment_method = ANY (ARRAY['cash_wallet'::text, 'tokens'::text, 'subscription_entitlement'::text, 'food_credit'::text, 'card'::text]))),
  CONSTRAINT "orders_pkey" PRIMARY KEY (id),
  CONSTRAINT "orders_reference_key" UNIQUE (reference),
  CONSTRAINT "orders_status_check" CHECK ((status = ANY (ARRAY['pending'::text, 'confirmed'::text, 'fulfilled'::text, 'cancelled'::text])))
);

ALTER TABLE "public"."orders"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."otp_codes" (
  "id"              uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"     uuid                     NOT NULL,
  "code_hash"       text                     NOT NULL,
  "purpose"         text                     NOT NULL DEFAULT 'food_credit'::text,
  "expires_at"      timestamp with time zone NOT NULL,
  "consumed"        boolean                  NOT NULL DEFAULT false,
  "failed_attempts" integer                  NOT NULL DEFAULT 0,
  "created_at"      timestamp with time zone NOT NULL DEFAULT now(),
  "phone"           text,
  CONSTRAINT "otp_codes_pkey" PRIMARY KEY (id),
  CONSTRAINT "otp_codes_purpose_check" CHECK ((purpose = ANY (ARRAY['food_credit'::text, 'phone_verification'::text])))
);

ALTER TABLE "public"."otp_codes"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."outlet_plan_prices" (
  "id"         uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "outlet_id"  uuid                     NOT NULL,
  "plan"       text                     NOT NULL,
  "tier"       text                     NOT NULL,
  "price_kobo" bigint                   NOT NULL,
  "is_active"  boolean                  NOT NULL DEFAULT true,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "outlet_plan_prices_outlet_id_plan_tier_key" UNIQUE (outlet_id, plan, tier),
  CONSTRAINT "outlet_plan_prices_pkey" PRIMARY KEY (id),
  CONSTRAINT "outlet_plan_prices_plan_check" CHECK ((plan = ANY (ARRAY['weekend'::text, 'weekly'::text, 'monthly'::text]))),
  CONSTRAINT "outlet_plan_prices_price_kobo_check" CHECK ((price_kobo >= 0)),
  CONSTRAINT "outlet_plan_prices_tier_check" CHECK ((tier = ANY (ARRAY['basic'::text, 'standard'::text, 'turbo'::text])))
);

ALTER TABLE "public"."outlet_plan_prices"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."outlet_staff" (
  "id"         uuid NOT NULL DEFAULT gen_random_uuid(),
  "user_id"    uuid NOT NULL,
  "outlet_id"  uuid NOT NULL,
  "staff_role" text NOT NULL,
  "status"     text NOT NULL DEFAULT 'active'::text,
  CONSTRAINT "outlet_staff_pkey" PRIMARY KEY (id),
  CONSTRAINT "outlet_staff_staff_role_check" CHECK ((staff_role = ANY (ARRAY['outlet_manager'::text, 'outlet_staff'::text]))),
  CONSTRAINT "outlet_staff_status_check" CHECK ((status = ANY (ARRAY['active'::text, 'suspended'::text]))),
  CONSTRAINT "outlet_staff_user_id_outlet_id_staff_role_key" UNIQUE (user_id, outlet_id, staff_role)
);

ALTER TABLE "public"."outlet_staff"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."outlet_telegram_chats" (
  "id"         uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "outlet_id"  uuid                     NOT NULL,
  "chat_id"    bigint                   NOT NULL,
  "chat_title" text,
  "chat_type"  text                     NOT NULL,
  "linked_by"  uuid,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "outlet_telegram_chats_chat_type_check" CHECK ((chat_type = ANY (ARRAY['private'::text, 'group'::text, 'supergroup'::text, 'channel'::text]))),
  CONSTRAINT "outlet_telegram_chats_outlet_id_chat_id_key" UNIQUE (outlet_id, chat_id),
  CONSTRAINT "outlet_telegram_chats_pkey" PRIMARY KEY (id)
);

ALTER TABLE "public"."outlet_telegram_chats"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."outlet_transfer_applications" (
  "id"             uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"    uuid                     NOT NULL,
  "from_outlet_id" uuid                     NOT NULL,
  "to_outlet_id"   uuid                     NOT NULL,
  "fee_method"     text                     NOT NULL,
  "fee_amount"     bigint                   NOT NULL,
  "status"         text                     NOT NULL DEFAULT 'submitted'::text,
  "reference"      text                     NOT NULL,
  "reviewed_by"    uuid,
  "decided_at"     timestamp with time zone,
  "completed_at"   timestamp with time zone,
  "created_at"     timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "outlet_transfer_applications_fee_method_check" CHECK ((fee_method = ANY (ARRAY['cash'::text, 'tokens'::text]))),
  CONSTRAINT "outlet_transfer_applications_pkey" PRIMARY KEY (id),
  CONSTRAINT "outlet_transfer_applications_reference_key" UNIQUE (reference),
  CONSTRAINT "outlet_transfer_applications_status_check"
    CHECK ((status = ANY (ARRAY['submitted'::text, 'under_review'::text, 'approved'::text, 'rejected'::text, 'withdrawn'::text, 'completed'::text])))
);

ALTER TABLE "public"."outlet_transfer_applications"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."outlets" (
  "id"                         uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "name"                       text                     NOT NULL,
  "code"                       text                     NOT NULL,
  "location"                   text,
  "address"                    text,
  "contact_phone"              text,
  "contact_email"              text,
  "status"                     text                     NOT NULL DEFAULT 'active'::text,
  "created_at"                 timestamp with time zone NOT NULL DEFAULT now(),
  "delivery_fee_kobo"          bigint                   NOT NULL DEFAULT 60000,
  "price_edit_locked"          boolean                  NOT NULL DEFAULT false,
  "subscription_meal_cap_kobo" bigint                   NOT NULL DEFAULT 200000,
  "meal_cap_kobo"              bigint                   NOT NULL DEFAULT 200000,
  "manager_push_policy"        text                     NOT NULL DEFAULT 'on'::text,
  "loan_rate_7d_pct"           integer                  NOT NULL DEFAULT 15,
  "loan_rate_14d_pct"          integer                  NOT NULL DEFAULT 25,
  "loan_rate_30d_pct"          integer                  NOT NULL DEFAULT 50,
  CONSTRAINT "outlets_code_key" UNIQUE (code),
  CONSTRAINT "outlets_delivery_fee_nonnegative" CHECK ((delivery_fee_kobo >= 0)),
  CONSTRAINT "outlets_loan_rate_14d_pct_check" CHECK (((loan_rate_14d_pct >= 0) AND (loan_rate_14d_pct <= 100))),
  CONSTRAINT "outlets_loan_rate_30d_pct_check" CHECK (((loan_rate_30d_pct >= 0) AND (loan_rate_30d_pct <= 100))),
  CONSTRAINT "outlets_loan_rate_7d_pct_check" CHECK (((loan_rate_7d_pct >= 0) AND (loan_rate_7d_pct <= 100))),
  CONSTRAINT "outlets_manager_push_policy_check" CHECK ((manager_push_policy = ANY (ARRAY['on'::text, 'off'::text, 'locked'::text]))),
  CONSTRAINT "outlets_meal_cap_valid" CHECK (((meal_cap_kobo > 0) AND (meal_cap_kobo <= '9007199254740991'::bigint))),
  CONSTRAINT "outlets_pkey" PRIMARY KEY (id),
  CONSTRAINT "outlets_status_check" CHECK ((status = ANY (ARRAY['active'::text, 'suspended'::text, 'inactive'::text]))),
  CONSTRAINT "outlets_subscription_meal_cap_nonnegative" CHECK ((subscription_meal_cap_kobo >= 0))
);

ALTER TABLE "public"."outlets"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."payment_transactions" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"        uuid                     NOT NULL,
  "purpose"            text                     NOT NULL,
  "amount_kobo"        bigint                   NOT NULL,
  "paystack_reference" text                     NOT NULL,
  "status"             text                     NOT NULL DEFAULT 'pending'::text,
  "related_id"         uuid,
  "idempotency_key"    text,
  "payload"            jsonb,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  "verified_at"        timestamp with time zone,
  "checkout_snapshot"  jsonb,
  CONSTRAINT "payment_transactions_idempotency_key_key" UNIQUE (idempotency_key),
  CONSTRAINT "payment_transactions_paystack_reference_key" UNIQUE (paystack_reference),
  CONSTRAINT "payment_transactions_pkey" PRIMARY KEY (id),
  CONSTRAINT "payment_transactions_purpose_check"
    CHECK ((purpose = ANY (ARRAY['wallet_funding'::text, 'subscription'::text, 'order_payment'::text, 'outlet_transfer_fee'::text, 'loan_repayment'::text]))),
  CONSTRAINT "payment_transactions_status_check" CHECK ((status = ANY (ARRAY['pending'::text, 'success'::text, 'failed'::text])))
);

ALTER TABLE "public"."payment_transactions"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."profiles" (
  "id"                         uuid                     NOT NULL,
  "full_name"                  text                     NOT NULL,
  "email"                      text,
  "phone"                      text,
  "outlet_id"                  uuid,
  "customer_code"              text                     NOT NULL,
  "referral_code"              text                     NOT NULL,
  "is_active"                  boolean                  NOT NULL DEFAULT true,
  "verification_status"        text                     NOT NULL DEFAULT 'unverified'::text,
  "created_at"                 timestamp with time zone NOT NULL DEFAULT now(),
  "gender"                     text,
  "date_of_birth"              date,
  "avatar_url"                 text,
  "leaderboard_opt_in"         boolean                  NOT NULL DEFAULT false,
  "outlet_order_alarm_enabled" boolean                  NOT NULL DEFAULT true,
  CONSTRAINT "profiles_customer_code_format" CHECK ((customer_code ~ '^CD[0-9]{6}$'::text)),
  CONSTRAINT "profiles_customer_code_key" UNIQUE (customer_code),
  CONSTRAINT "profiles_gender_check" CHECK ((gender = ANY (ARRAY['male'::text, 'female'::text]))),
  CONSTRAINT "profiles_pkey" PRIMARY KEY (id),
  CONSTRAINT "profiles_referral_code_format" CHECK ((referral_code ~ '^CD[0-9]{6}$'::text)),
  CONSTRAINT "profiles_referral_code_key" UNIQUE (referral_code),
  CONSTRAINT "profiles_verification_status_check" CHECK ((verification_status = ANY (ARRAY['unverified'::text, 'verified'::text])))
);

ALTER TABLE "public"."profiles"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."referrals" (
  "id"            uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "referrer_id"   uuid                     NOT NULL,
  "referred_id"   uuid                     NOT NULL,
  "status"        text                     NOT NULL DEFAULT 'registered'::text,
  "locked_tokens" bigint                   NOT NULL DEFAULT 0,
  "rewarded_at"   timestamp with time zone,
  "created_at"    timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "referrals_pkey" PRIMARY KEY (id),
  CONSTRAINT "referrals_referred_id_key" UNIQUE (referred_id),
  CONSTRAINT "referrals_status_check" CHECK ((status = ANY (ARRAY['registered'::text, 'locked'::text, 'qualified'::text, 'rewarded'::text])))
);

ALTER TABLE "public"."referrals"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."request_rate_limits" (
  "key_hash"          text                     NOT NULL,
  "window_started_at" timestamp with time zone NOT NULL DEFAULT now(),
  "requests"          integer                  NOT NULL,
  CONSTRAINT "request_rate_limits_key_hash_check" CHECK ((key_hash ~ '^[a-f0-9]{64}$'::text)),
  CONSTRAINT "request_rate_limits_pkey" PRIMARY KEY (key_hash),
  CONSTRAINT "request_rate_limits_requests_check" CHECK ((requests > 0))
);

ALTER TABLE "public"."request_rate_limits"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."subscriptions" (
  "id"                uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"       uuid                     NOT NULL,
  "outlet_id"         uuid                     NOT NULL,
  "plan"              text                     NOT NULL,
  "tier"              text                     NOT NULL,
  "price_kobo"        bigint                   NOT NULL,
  "status"            text                     NOT NULL DEFAULT 'awaiting_payment'::text,
  "start_date"        date,
  "end_date"          date,
  "payment_reference" text,
  "created_at"        timestamp with time zone NOT NULL DEFAULT now(),
  "activated_at"      timestamp with time zone,
  CONSTRAINT "subscriptions_payment_reference_key" UNIQUE (payment_reference),
  CONSTRAINT "subscriptions_pkey" PRIMARY KEY (id),
  CONSTRAINT "subscriptions_plan_check" CHECK ((plan = ANY (ARRAY['weekend'::text, 'weekly'::text, 'monthly'::text]))),
  CONSTRAINT "subscriptions_status_check"
    CHECK ((status = ANY (ARRAY['available'::text, 'awaiting_payment'::text, 'active'::text, 'expired'::text, 'cancelled'::text, 'suspended'::text, 'renewal_pending'::text]))),
  CONSTRAINT "subscriptions_tier_check" CHECK ((tier = ANY (ARRAY['basic'::text, 'standard'::text, 'turbo'::text])))
);

ALTER TABLE "public"."subscriptions"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."system_config" (
  "key"        text                     NOT NULL,
  "value"      jsonb                    NOT NULL,
  "updated_at" timestamp with time zone NOT NULL DEFAULT now(),
  "updated_by" uuid,
  CONSTRAINT "system_config_pkey" PRIMARY KEY (key)
);

ALTER TABLE "public"."system_config"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."telegram_link_codes" (
  "code_hash"  text                     NOT NULL,
  "outlet_id"  uuid                     NOT NULL,
  "created_by" uuid                     NOT NULL,
  "expires_at" timestamp with time zone NOT NULL,
  "used_at"    timestamp with time zone,
  "created_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "telegram_link_codes_pkey" PRIMARY KEY (code_hash)
);

ALTER TABLE "public"."telegram_link_codes"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."telegram_order_alert_claims" (
  "order_id"   uuid                     NOT NULL,
  "claimed_at" timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "telegram_order_alert_claims_pkey" PRIMARY KEY (order_id)
);

ALTER TABLE "public"."telegram_order_alert_claims"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."token_accounts" (
  "customer_id"         uuid                     NOT NULL,
  "available_tokens"    bigint                   NOT NULL DEFAULT 0,
  "locked_tokens"       bigint                   NOT NULL DEFAULT 0,
  "updated_at"          timestamp with time zone NOT NULL DEFAULT now(),
  "transferable_tokens" bigint                   NOT NULL DEFAULT 0,
  CONSTRAINT "token_accounts_available_tokens_check" CHECK ((available_tokens >= 0)),
  CONSTRAINT "token_accounts_locked_tokens_check" CHECK ((locked_tokens >= 0)),
  CONSTRAINT "token_accounts_pkey" PRIMARY KEY (customer_id),
  CONSTRAINT "token_accounts_transferable_tokens_valid" CHECK (((transferable_tokens >= 0) AND (transferable_tokens <= available_tokens)))
);

ALTER TABLE "public"."token_accounts"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."token_ledger" (
  "id"                  uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"         uuid                     NOT NULL,
  "tx_type"             text                     NOT NULL,
  "amount"              bigint                   NOT NULL,
  "to_available"        bigint                   NOT NULL DEFAULT 0,
  "to_locked"           bigint                   NOT NULL DEFAULT 0,
  "available_after"     bigint                   NOT NULL,
  "locked_after"        bigint                   NOT NULL,
  "reference"           text                     NOT NULL,
  "related_transfer_id" uuid,
  "related_customer_id" uuid,
  "description"         text,
  "created_at"          timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "token_ledger_pkey" PRIMARY KEY (id),
  CONSTRAINT "token_ledger_tx_type_check"
    CHECK
    ((tx_type = ANY (ARRAY['welcome'::text, 'referral_locked'::text, 'referral_unlock'::text, 'transfer_in'::text, 'transfer_out'::text, 'transfer_fee'::text, 'spend'::text,
    'expiry'::text, 'reversal'::text, 'admin'::text, 'reward'::text, 'purchase'::text])))
);

ALTER TABLE "public"."token_ledger"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."token_transfers" (
  "id"               uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "sender_id"        uuid                     NOT NULL,
  "recipient_id"     uuid                     NOT NULL,
  "principal_tokens" bigint                   NOT NULL,
  "fee_tokens"       bigint                   NOT NULL DEFAULT 10,
  "status"           text                     NOT NULL DEFAULT 'success'::text,
  "reference"        text                     NOT NULL,
  "created_at"       timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "token_transfers_pkey" PRIMARY KEY (id),
  CONSTRAINT "token_transfers_principal_tokens_check" CHECK ((principal_tokens > 0)),
  CONSTRAINT "token_transfers_reference_key" UNIQUE (reference),
  CONSTRAINT "token_transfers_status_check" CHECK ((status = ANY (ARRAY['pending'::text, 'success'::text, 'failed'::text])))
);

ALTER TABLE "public"."token_transfers"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."user_roles" (
  "id"      uuid NOT NULL DEFAULT gen_random_uuid(),
  "user_id" uuid NOT NULL,
  CONSTRAINT "user_roles_pkey" PRIMARY KEY (id)
);

ALTER TABLE "public"."user_roles"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."wallet_ledger" (
  "id"                 uuid                     NOT NULL DEFAULT gen_random_uuid(),
  "customer_id"        uuid                     NOT NULL,
  "tx_type"            text                     NOT NULL,
  "amount_kobo"        bigint                   NOT NULL,
  "balance_after_kobo" bigint                   NOT NULL,
  "reference"          text                     NOT NULL,
  "related_payment_id" uuid,
  "related_order_id"   uuid,
  "related_loan_id"    uuid,
  "description"        text,
  "created_at"         timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "wallet_ledger_pkey" PRIMARY KEY (id),
  CONSTRAINT "wallet_ledger_tx_type_check" CHECK ((tx_type = ANY (ARRAY['funding'::text, 'debit'::text, 'refund'::text, 'fee'::text, 'reversal'::text, 'admin'::text])))
);

ALTER TABLE "public"."wallet_ledger"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."wallets" (
  "customer_id"  uuid                     NOT NULL,
  "balance_kobo" bigint                   NOT NULL DEFAULT 0,
  "updated_at"   timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "wallets_balance_kobo_check" CHECK ((balance_kobo >= 0)),
  CONSTRAINT "wallets_pkey" PRIMARY KEY (customer_id)
);

ALTER TABLE "public"."wallets"
  ENABLE ROW LEVEL SECURITY;

CREATE TABLE "public"."web_push_vapid_keys" (
  "id"          boolean                  NOT NULL DEFAULT true,
  "public_key"  text                     NOT NULL,
  "private_key" text                     NOT NULL,
  "created_at"  timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT "web_push_vapid_keys_id_check" CHECK (id),
  CONSTRAINT "web_push_vapid_keys_pkey" PRIMARY KEY (id)
);

ALTER TABLE "public"."web_push_vapid_keys"
  ENABLE ROW LEVEL SECURITY;

CREATE TYPE "public"."app_role" AS ENUM (
  'customer',
  'outlet_manager',
  'outlet_staff',
  'central_admin'
);

ALTER TABLE "public"."user_roles"
  ADD COLUMN "role" public.app_role NOT NULL;

CREATE OR REPLACE FUNCTION public.accrue_loan_overdue (
  p_loan_id uuid
)
  RETURNS bigint
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE l record; v_days bigint; v_charge bigint; v_overdue bigint;
BEGIN
  SELECT * INTO l FROM public.loans WHERE id = p_loan_id FOR UPDATE;
  IF NOT FOUND THEN RETURN 0; END IF;
  IF l.status NOT IN ('active', 'partially_repaid', 'overdue') OR now() <= l.due_at THEN RETURN l.overdue_kobo; END IF;
  IF public.loan_outstanding_kobo(l.id) <= 0 THEN RETURN l.overdue_kobo; END IF;
  v_days := floor(extract(epoch FROM (now() - l.due_at)) / 86400)::bigint;
  v_charge := (l.total_due_kobo * 10 * v_days) / 100;
  UPDATE public.loans SET overdue_kobo = greatest(overdue_kobo, v_charge), status = 'overdue'
    WHERE id = l.id RETURNING overdue_kobo INTO v_overdue;
  RETURN v_overdue;
END; $function$;

CREATE OR REPLACE FUNCTION public.activate_subscription (
  p_subscription_id uuid,
  p_reference       text
)
  RETURNS boolean
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
declare
  s record;
  v_start date;
  v_end date;
  d date;
begin
  select * into s from public.subscriptions where id = p_subscription_id for update;
  if not found then raise exception 'Subscription not found'; end if;
  if s.status = 'active' then return false; end if; -- idempotent
  if s.status not in ('awaiting_payment','renewal_pending') then raise exception 'Subscription cannot be activated from status %', s.status; end if;

  if s.plan = 'weekend' then
    v_start := ((now() at time zone 'Africa/Lagos')::date + ((6 - extract(dow from (now() at time zone 'Africa/Lagos')::date)::int + 7) % 7));
    if extract(dow from (now() at time zone 'Africa/Lagos')::date) = 5 then v_start := (now() at time zone 'Africa/Lagos')::date; end if;
    v_end := v_start + 2; -- Friday..Sunday
  elsif s.plan = 'weekly' then
    v_start := (now() at time zone 'Africa/Lagos')::date;
    v_end := v_start + 6;
  else
    v_start := (now() at time zone 'Africa/Lagos')::date;
    v_end := (v_start + interval '1 month - 1 day')::date;
  end if;

  update public.subscriptions
    set status = 'active', start_date = v_start, end_date = v_end, activated_at = now(), payment_reference = p_reference
    where id = s.id;

  d := v_start;
  while d <= v_end loop
    if s.plan = 'weekend' and extract(dow from d) not in (5,6,0) then
      d := d + 1; continue;
    end if;
    insert into public.meal_entitlements (subscription_id, customer_id, service_date, allowance)
      values (s.id, s.customer_id, d,
        case s.tier when 'basic' then 1 when 'standard' then 2 else 3 end)
      on conflict (subscription_id, service_date) do nothing;
    d := d + 1;
  end loop;

  insert into public.notifications (customer_id, title, body)
    values (s.customer_id, 'Subscription active', 'Your ' || s.plan || ' (' || s.tier || ') subscription is active until ' || v_end::text || '.');
  return true;
end;
$function$;

CREATE OR REPLACE FUNCTION public.add_transferable_tokens_from_ledger()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN
  IF NEW.tx_type IN ('referral_unlock', 'reward', 'purchase', 'transfer_in')
     AND NEW.to_available > 0 THEN
    UPDATE public.token_accounts
    SET transferable_tokens = LEAST(available_tokens, transferable_tokens + NEW.to_available),
        updated_at = now()
    WHERE customer_id = NEW.customer_id;
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_adjust_balances (
  p_customer        uuid,
  p_cash_delta_kobo bigint,
  p_token_delta     bigint,
  p_reason          text,
  p_reference       text   DEFAULT NULL::text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_cash_delta bigint := COALESCE(p_cash_delta_kobo, 0);
  v_token_delta bigint := COALESCE(p_token_delta, 0);
  v_cash_before bigint;
  v_cash_after bigint;
  v_tokens_before bigint;
  v_tokens_after bigint;
  v_locked_tokens bigint;
  v_reference text := COALESCE(NULLIF(btrim(p_reference), ''), 'HQ-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 12)));
BEGIN PERFORM public.require_active_user();
  IF NOT public.is_central_admin() THEN
    RAISE EXCEPTION 'Forbidden: central administrators only';
  END IF;
  IF p_customer IS NULL THEN
    RAISE EXCEPTION 'Customer is required';
  END IF;
  IF v_cash_delta = 0 AND v_token_delta = 0 THEN
    RAISE EXCEPTION 'Enter a cash or token adjustment';
  END IF;
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN
    RAISE EXCEPTION 'A reason is required';
  END IF;
  IF length(btrim(p_reason)) > 500 THEN
    RAISE EXCEPTION 'Reason must be 500 characters or fewer';
  END IF;
  IF length(v_reference) > 100 THEN
    RAISE EXCEPTION 'Reference must be 100 characters or fewer';
  END IF;

  PERFORM 1 FROM public.profiles WHERE id = p_customer;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Customer not found';
  END IF;

  SELECT balance_kobo INTO v_cash_before
  FROM public.wallets
  WHERE customer_id = p_customer
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Wallet not found';
  END IF;

  SELECT available_tokens, locked_tokens INTO v_tokens_before, v_locked_tokens
  FROM public.token_accounts
  WHERE customer_id = p_customer
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Token account not found';
  END IF;

  v_cash_after := v_cash_before + v_cash_delta;
  v_tokens_after := v_tokens_before + v_token_delta;
  IF v_cash_after < 0 THEN
    RAISE EXCEPTION 'Cash debit exceeds the wallet balance';
  END IF;
  IF v_tokens_after < 0 THEN
    RAISE EXCEPTION 'Token debit exceeds available tokens';
  END IF;

  IF v_cash_delta <> 0 THEN
    UPDATE public.wallets
    SET balance_kobo = v_cash_after, updated_at = now()
    WHERE customer_id = p_customer;

    INSERT INTO public.wallet_ledger (
      customer_id, tx_type, amount_kobo, balance_after_kobo, reference, description
    ) VALUES (
      p_customer, 'admin', v_cash_delta, v_cash_after, v_reference,
      'Headquarters cash adjustment: ' || btrim(p_reason)
    );
  END IF;

  IF v_token_delta <> 0 THEN
    UPDATE public.token_accounts
    SET available_tokens = v_tokens_after, updated_at = now()
    WHERE customer_id = p_customer;

    INSERT INTO public.token_ledger (
      customer_id, tx_type, amount, to_available, available_after, locked_after, reference, description
    ) VALUES (
      p_customer, 'admin', v_token_delta, v_token_delta, v_tokens_after, v_locked_tokens, v_reference,
      'Headquarters token adjustment: ' || btrim(p_reason)
    );
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (
    v_actor,
    'admin_adjust_balances',
    'profiles',
    p_customer::text,
    jsonb_build_object(
      'reference', v_reference,
      'cash_delta_kobo', v_cash_delta,
      'cash_before_kobo', v_cash_before,
      'cash_after_kobo', v_cash_after,
      'token_delta', v_token_delta,
      'tokens_before', v_tokens_before,
      'tokens_after', v_tokens_after,
      'reason', btrim(p_reason)
    )
  );

  RETURN jsonb_build_object(
    'reference', v_reference,
    'cash_balance_kobo', v_cash_after,
    'available_tokens', v_tokens_after,
    'locked_tokens', v_locked_tokens
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_adjust_credit_limit (
  p_customer       uuid,
  p_new_limit_kobo bigint,
  p_reason         text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
declare
  v_actor uuid := auth.uid();
  v_prev bigint;
BEGIN PERFORM public.require_active_user();
  if not public.is_central_admin() then raise exception 'Forbidden'; end if;
  if p_reason is null or btrim(p_reason) = '' then raise exception 'A reason is required'; end if;
  select credit_limit_kobo into v_prev from public.customer_credit where customer_id = p_customer;
  if v_prev is null then raise exception 'Customer has no credit account'; end if;
  update public.customer_credit set credit_limit_kobo = p_new_limit_kobo, updated_at = now() where customer_id = p_customer;
  insert into public.credit_limit_history (customer_id, previous_limit_kobo, new_limit_kobo, adjustment_type, notes)
    values (p_customer, v_prev, p_new_limit_kobo, 'manual', p_reason);
  insert into public.audit_logs (actor_id, action, entity, entity_id, details)
    values (v_actor, 'adjust_credit_limit', 'customer_credit', p_customer::text, jsonb_build_object('previous', v_prev, 'new', p_new_limit_kobo, 'reason', p_reason));
  return jsonb_build_object('previous', v_prev, 'new', p_new_limit_kobo);
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_clear_manager_role (
  p_user_id uuid
)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN
  DELETE FROM public.user_roles
  WHERE user_id = p_user_id
    AND role = 'outlet_manager'
    AND NOT EXISTS (
      SELECT 1 FROM public.outlet_staff
      WHERE user_id = p_user_id
        AND staff_role = 'outlet_manager'
        AND status = 'active'
    );
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_delete_customer (
  p_customer uuid,
  p_reason   text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_profile record;
  v_wallet_balance bigint;
  v_available_tokens bigint;
  v_locked_tokens bigint;
BEGIN PERFORM public.require_active_user();
  IF NOT public.is_central_admin() THEN
    RAISE EXCEPTION 'Forbidden: central administrators only';
  END IF;
  IF p_customer IS NULL THEN
    RAISE EXCEPTION 'Customer is required';
  END IF;
  IF p_customer = auth.uid() THEN
    RAISE EXCEPTION 'You cannot delete your own Headquarters account';
  END IF;
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN
    RAISE EXCEPTION 'A reason is required';
  END IF;
  IF length(btrim(p_reason)) > 500 THEN
    RAISE EXCEPTION 'Reason must be 500 characters or fewer';
  END IF;

  SELECT id, full_name, email, customer_code INTO v_profile
  FROM public.profiles WHERE id = p_customer FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Customer not found';
  END IF;

  IF EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = p_customer AND role <> 'customer') THEN
    RAISE EXCEPTION 'Staff and Headquarters accounts must be retired through their role controls';
  END IF;

  SELECT balance_kobo INTO v_wallet_balance FROM public.wallets WHERE customer_id = p_customer FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Wallet not found';
  END IF;
  SELECT available_tokens, locked_tokens INTO v_available_tokens, v_locked_tokens
  FROM public.token_accounts WHERE customer_id = p_customer FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Token account not found';
  END IF;
  IF v_wallet_balance <> 0 OR v_available_tokens <> 0 OR v_locked_tokens <> 0 THEN
    RAISE EXCEPTION 'Customer must have zero cash and token balances before deletion';
  END IF;

  IF EXISTS (SELECT 1 FROM public.orders WHERE customer_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.subscriptions WHERE customer_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.loans WHERE customer_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.loan_repayments WHERE customer_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.payment_transactions WHERE customer_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.outlet_transfer_applications WHERE customer_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.referrals WHERE referrer_id = p_customer OR referred_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.token_transfers WHERE sender_id = p_customer OR recipient_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.wallet_ledger WHERE customer_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.token_ledger WHERE customer_id = p_customer AND tx_type <> 'welcome')
    OR EXISTS (SELECT 1 FROM public.credit_limit_history WHERE customer_id = p_customer)
    OR EXISTS (SELECT 1 FROM public.meal_entitlements WHERE customer_id = p_customer)
  THEN
    RAISE EXCEPTION 'Customer has historical records; freeze the account instead';
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (auth.uid(), 'delete_customer', 'profiles', p_customer::text,
    jsonb_build_object('full_name', v_profile.full_name, 'email', v_profile.email, 'customer_code', v_profile.customer_code, 'reason', btrim(p_reason)));

  DELETE FROM public.profiles WHERE id = p_customer;
  RETURN jsonb_build_object('customer_id', p_customer, 'deleted', true);
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_delete_outlet (
  p_outlet_id uuid
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_outlet public.outlets;
  v_customer_count bigint;
  v_order_count bigint;
  v_subscription_count bigint;
  v_loan_count bigint;
  v_transfer_count bigint;
BEGIN PERFORM public.require_active_user();
  IF NOT public.is_central_admin() THEN
    RAISE EXCEPTION 'Forbidden: central administrators only';
  END IF;
  IF p_outlet_id IS NULL THEN
    RAISE EXCEPTION 'Outlet is required';
  END IF;

  SELECT * INTO v_outlet FROM public.outlets WHERE id = p_outlet_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Outlet not found';
  END IF;

  SELECT count(*) INTO v_customer_count FROM public.profiles WHERE outlet_id = p_outlet_id;
  SELECT count(*) INTO v_order_count FROM public.orders WHERE outlet_id = p_outlet_id;
  SELECT count(*) INTO v_subscription_count FROM public.subscriptions WHERE outlet_id = p_outlet_id;
  SELECT count(*) INTO v_loan_count FROM public.loans WHERE outlet_id = p_outlet_id;
  SELECT count(*) INTO v_transfer_count
  FROM public.outlet_transfer_applications
  WHERE from_outlet_id = p_outlet_id OR to_outlet_id = p_outlet_id;

  IF v_customer_count > 0 OR v_order_count > 0 OR v_subscription_count > 0 OR v_loan_count > 0 OR v_transfer_count > 0 THEN
    RAISE EXCEPTION 'Outlet has customers or historical records; mark it inactive instead';
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (auth.uid(), 'delete_outlet', 'outlets', p_outlet_id::text,
    jsonb_build_object('name', v_outlet.name, 'code', v_outlet.code, 'status', v_outlet.status));

  DELETE FROM public.outlets WHERE id = p_outlet_id;
  RETURN jsonb_build_object('outlet_id', p_outlet_id, 'deleted', true);
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_remove_outlet_manager (
  p_outlet_id uuid,
  p_reason    text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_assignment record;
BEGIN PERFORM public.require_active_user();
  IF NOT public.is_central_admin() THEN RAISE EXCEPTION 'Forbidden: central administrators only'; END IF;
  IF p_outlet_id IS NULL THEN RAISE EXCEPTION 'Outlet is required'; END IF;
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN RAISE EXCEPTION 'A reason is required'; END IF;
  IF length(btrim(p_reason)) > 500 THEN RAISE EXCEPTION 'Reason must be 500 characters or fewer'; END IF;

  SELECT id, user_id, status INTO v_assignment
  FROM public.outlet_staff
  WHERE outlet_id = p_outlet_id AND staff_role = 'outlet_manager'
  ORDER BY CASE WHEN status = 'active' THEN 0 ELSE 1 END, id
  LIMIT 1
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'No manager is assigned to this outlet'; END IF;

  DELETE FROM public.outlet_staff WHERE id = v_assignment.id;
  PERFORM public.admin_clear_manager_role(v_assignment.user_id);

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (
    auth.uid(), 'remove_outlet_manager', 'outlet_staff', v_assignment.id::text,
    jsonb_build_object('outlet_id', p_outlet_id, 'manager_id', v_assignment.user_id, 'previous_status', v_assignment.status, 'reason', btrim(p_reason))
  );
  RETURN jsonb_build_object('outlet_id', p_outlet_id, 'manager_id', v_assignment.user_id, 'action', 'removed');
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_replace_outlet_manager (
  p_outlet_id   uuid,
  p_new_user_id uuid,
  p_reason      text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_old record;
  v_new_name text;
  v_had_old boolean := false;
BEGIN PERFORM public.require_active_user();
  IF NOT public.is_central_admin() THEN RAISE EXCEPTION 'Forbidden: central administrators only'; END IF;
  IF p_outlet_id IS NULL OR p_new_user_id IS NULL THEN RAISE EXCEPTION 'Outlet and replacement manager are required'; END IF;
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN RAISE EXCEPTION 'A reason is required'; END IF;
  IF length(btrim(p_reason)) > 500 THEN RAISE EXCEPTION 'Reason must be 500 characters or fewer'; END IF;

  SELECT full_name INTO v_new_name FROM public.profiles WHERE id = p_new_user_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Replacement manager profile not found'; END IF;

  SELECT id, user_id, status INTO v_old
  FROM public.outlet_staff
  WHERE outlet_id = p_outlet_id AND staff_role = 'outlet_manager'
  ORDER BY CASE WHEN status = 'active' THEN 0 ELSE 1 END, id
  LIMIT 1
  FOR UPDATE;
  v_had_old := FOUND;
  IF v_had_old AND v_old.user_id = p_new_user_id THEN RAISE EXCEPTION 'Replacement manager is already assigned to this outlet'; END IF;

  IF v_had_old THEN
    DELETE FROM public.outlet_staff WHERE id = v_old.id;
    PERFORM public.admin_clear_manager_role(v_old.user_id);
  END IF;

  INSERT INTO public.outlet_staff (user_id, outlet_id, staff_role, status)
  VALUES (p_new_user_id, p_outlet_id, 'outlet_manager', 'active')
  ON CONFLICT (user_id, outlet_id, staff_role)
  DO UPDATE SET status = 'active';
  INSERT INTO public.user_roles (user_id, role)
  VALUES (p_new_user_id, 'outlet_manager')
  ON CONFLICT (user_id, role) DO NOTHING;

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (
    auth.uid(), 'replace_outlet_manager', 'outlet_staff', p_outlet_id::text,
    jsonb_build_object('outlet_id', p_outlet_id, 'old_manager_id', CASE WHEN v_had_old THEN v_old.user_id ELSE NULL END, 'new_manager_id', p_new_user_id, 'new_manager_name', v_new_name, 'reason', btrim(p_reason))
  );
  RETURN jsonb_build_object('outlet_id', p_outlet_id, 'old_manager_id', CASE WHEN v_had_old THEN v_old.user_id ELSE NULL END, 'new_manager_id', p_new_user_id, 'action', 'replaced');
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_account_status (
  p_customer  uuid,
  p_is_active boolean,
  p_reason    text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_actor uuid := auth.uid();
  v_previous boolean;
BEGIN PERFORM public.require_active_user();
  IF NOT public.is_central_admin() THEN
    RAISE EXCEPTION 'Forbidden: central administrators only';
  END IF;
  IF p_customer IS NULL THEN
    RAISE EXCEPTION 'Customer is required';
  END IF;
  IF p_is_active IS NULL THEN
    RAISE EXCEPTION 'Account status is required';
  END IF;
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN
    RAISE EXCEPTION 'A reason is required';
  END IF;
  IF length(btrim(p_reason)) > 500 THEN
    RAISE EXCEPTION 'Reason must be 500 characters or fewer';
  END IF;

  SELECT is_active INTO v_previous
  FROM public.profiles
  WHERE id = p_customer
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Customer not found';
  END IF;

  UPDATE public.profiles
  SET is_active = p_is_active
  WHERE id = p_customer;

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (
    v_actor,
    CASE WHEN p_is_active THEN 'unfreeze_account' ELSE 'freeze_account' END,
    'profiles',
    p_customer::text,
    jsonb_build_object('previous_is_active', v_previous, 'is_active', p_is_active, 'reason', btrim(p_reason))
  );

  RETURN jsonb_build_object('customer_id', p_customer, 'previous_is_active', v_previous, 'is_active', p_is_active);
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_loan_restriction_exception (
  p_loan_id            uuid,
  p_ordering_restored  boolean,
  p_transfers_restored boolean,
  p_reason             text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE l record; previous jsonb;
BEGIN PERFORM public.require_active_user();
 IF auth.uid() IS NULL OR NOT public.is_central_admin() THEN RAISE EXCEPTION 'Forbidden: central administrators only'; END IF;
 IF p_reason IS NULL OR length(trim(p_reason))=0 OR length(p_reason)>500 OR p_ordering_restored IS NULL OR p_transfers_restored IS NULL THEN RAISE EXCEPTION 'A reason and both choices are required'; END IF;
 SELECT * INTO l FROM public.loans WHERE id=p_loan_id FOR UPDATE;
 IF NOT FOUND OR l.status NOT IN ('active','partially_repaid','overdue') THEN RAISE EXCEPTION 'Open loan not found'; END IF;
 SELECT to_jsonb(e) INTO previous FROM public.loan_restriction_exceptions e WHERE loan_id=p_loan_id;
 INSERT INTO public.loan_restriction_exceptions(loan_id,ordering_restored,transfers_restored,reason,updated_by)
 VALUES(p_loan_id,p_ordering_restored,p_transfers_restored,trim(p_reason),auth.uid())
 ON CONFLICT(loan_id) DO UPDATE SET ordering_restored=excluded.ordering_restored,transfers_restored=excluded.transfers_restored,reason=excluded.reason,updated_by=excluded.updated_by,updated_at=now();
 INSERT INTO public.audit_logs(actor_id,action,entity,entity_id,details) VALUES(auth.uid(),'set_loan_restriction_exception','loans',p_loan_id::text,jsonb_build_object('previous',previous,'ordering_restored',p_ordering_restored,'transfers_restored',p_transfers_restored,'reason',trim(p_reason)));
 RETURN jsonb_build_object('loan_id',p_loan_id,'ordering_restored',p_ordering_restored,'transfers_restored',p_transfers_restored);
END; $function$;

CREATE OR REPLACE FUNCTION public.admin_set_outlet_manager_suspension (
  p_outlet_id uuid,
  p_suspended boolean,
  p_reason    text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_assignment record;
  v_action text;
BEGIN PERFORM public.require_active_user();
  IF NOT public.is_central_admin() THEN RAISE EXCEPTION 'Forbidden: central administrators only'; END IF;
  IF p_outlet_id IS NULL THEN RAISE EXCEPTION 'Outlet is required'; END IF;
  IF p_suspended IS NULL THEN RAISE EXCEPTION 'Suspension status is required'; END IF;
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN RAISE EXCEPTION 'A reason is required'; END IF;
  IF length(btrim(p_reason)) > 500 THEN RAISE EXCEPTION 'Reason must be 500 characters or fewer'; END IF;

  SELECT id, user_id, status INTO v_assignment
  FROM public.outlet_staff
  WHERE outlet_id = p_outlet_id AND staff_role = 'outlet_manager'
  ORDER BY CASE WHEN status = CASE WHEN p_suspended THEN 'active' ELSE 'suspended' END THEN 0 ELSE 1 END, id
  LIMIT 1
  FOR UPDATE;
  IF NOT FOUND OR (p_suspended AND v_assignment.status <> 'active') OR (NOT p_suspended AND v_assignment.status <> 'suspended') THEN
    RAISE EXCEPTION 'Manager is already in the requested state or is not assigned to this outlet';
  END IF;

  UPDATE public.outlet_staff
  SET status = CASE WHEN p_suspended THEN 'suspended' ELSE 'active' END
  WHERE id = v_assignment.id;

  IF p_suspended THEN
    PERFORM public.admin_clear_manager_role(v_assignment.user_id);
    v_action := 'suspend_outlet_manager';
  ELSE
    INSERT INTO public.user_roles (user_id, role)
    VALUES (v_assignment.user_id, 'outlet_manager')
    ON CONFLICT (user_id, role) DO NOTHING;
    v_action := 'restore_outlet_manager';
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (
    auth.uid(), v_action, 'outlet_staff', v_assignment.id::text,
    jsonb_build_object('outlet_id', p_outlet_id, 'manager_id', v_assignment.user_id, 'previous_status', v_assignment.status, 'status', CASE WHEN p_suspended THEN 'suspended' ELSE 'active' END, 'reason', btrim(p_reason))
  );
  RETURN jsonb_build_object('outlet_id', p_outlet_id, 'manager_id', v_assignment.user_id, 'status', CASE WHEN p_suspended THEN 'suspended' ELSE 'active' END);
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_outlet_meal_cap (
  p_outlet_id uuid,
  p_cap_kobo  bigint
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_old bigint;
BEGIN PERFORM public.require_active_user();
 IF auth.uid() IS NULL OR NOT public.is_central_admin() THEN RAISE EXCEPTION 'Only headquarters can set the meal plan limit'; END IF;
 IF p_cap_kobo IS NULL OR p_cap_kobo < 0 OR p_cap_kobo > 9007199254740991 THEN RAISE EXCEPTION 'Enter a valid non-negative amount per meal'; END IF;
 SELECT subscription_meal_cap_kobo INTO v_old FROM public.outlets WHERE id=p_outlet_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Outlet not found'; END IF;
 UPDATE public.outlets SET subscription_meal_cap_kobo=p_cap_kobo WHERE id=p_outlet_id;
 INSERT INTO public.audit_logs(actor_id,action,entity,entity_id,details) VALUES(auth.uid(),'set_subscription_meal_cap','outlets',p_outlet_id::text,jsonb_build_object('previous_cap_kobo',v_old,'subscription_meal_cap_kobo',p_cap_kobo));
 RETURN jsonb_build_object('outlet_id',p_outlet_id,'subscription_meal_cap_kobo',p_cap_kobo);
END; $function$;

CREATE OR REPLACE FUNCTION public.admin_set_outlet_price_edit_lock (
  p_outlet_id uuid,
  p_locked    boolean,
  p_reason    text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_outlet public.outlets;
BEGIN PERFORM public.require_active_user();
  IF NOT public.is_central_admin() THEN
    RAISE EXCEPTION 'Forbidden: central administrators only';
  END IF;
  IF p_outlet_id IS NULL THEN
    RAISE EXCEPTION 'Outlet is required';
  END IF;
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN
    RAISE EXCEPTION 'A reason is required';
  END IF;
  IF length(btrim(p_reason)) > 500 THEN
    RAISE EXCEPTION 'Reason must be 500 characters or fewer';
  END IF;

  SELECT * INTO v_outlet
  FROM public.outlets
  WHERE id = p_outlet_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Outlet not found';
  END IF;

  UPDATE public.outlets
  SET price_edit_locked = p_locked
  WHERE id = p_outlet_id;

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (
    auth.uid(),
    CASE WHEN p_locked THEN 'lock_outlet_price_edits' ELSE 'unlock_outlet_price_edits' END,
    'outlets',
    p_outlet_id::text,
    jsonb_build_object(
      'outlet_name', v_outlet.name,
      'price_edit_locked', p_locked,
      'reason', btrim(p_reason)
    )
  );

  RETURN jsonb_build_object('outlet_id', p_outlet_id, 'price_edit_locked', p_locked);
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_set_outlet_push_policy (
  p_outlet_id uuid,
  p_policy    text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_previous text;
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_central_admin() THEN
    RAISE EXCEPTION 'Only headquarters can change outlet push notifications';
  END IF;
  IF p_policy IS NULL OR p_policy NOT IN ('on', 'off', 'locked') THEN
    RAISE EXCEPTION 'Invalid outlet push notification policy';
  END IF;

  SELECT manager_push_policy INTO v_previous
  FROM public.outlets WHERE id = p_outlet_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Outlet not found'; END IF;

  UPDATE public.outlets
  SET manager_push_policy = p_policy
  WHERE id = p_outlet_id;

  IF p_policy IN ('off', 'locked') THEN
    UPDATE public.manager_push_subscriptions
    SET enabled = false, updated_at = now()
    WHERE outlet_id = p_outlet_id;
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (
    auth.uid(), 'set_outlet_push_policy', 'outlets', p_outlet_id::text,
    jsonb_build_object('previous_policy', v_previous, 'policy', p_policy)
  );
  RETURN jsonb_build_object('outlet_id', p_outlet_id, 'policy', p_policy);
END;
$function$;

CREATE OR REPLACE FUNCTION public.admin_update_outlet_details (
  p_outlet_id uuid,
  p_patch     jsonb
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_old public.outlets%ROWTYPE; v_new public.outlets%ROWTYPE; v_cap bigint; v_key text;
BEGIN
 PERFORM public.require_active_user();
 IF auth.uid() IS NULL OR NOT coalesce(public.is_central_admin(),false) THEN RAISE EXCEPTION 'Forbidden: central administrators only'; END IF;
 IF p_patch IS NULL OR jsonb_typeof(p_patch)<>'object' OR p_patch='{}'::jsonb THEN RAISE EXCEPTION 'No outlet changes provided'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_object_keys(p_patch) k(key) WHERE key NOT IN ('name','code','location','address','contact_phone','contact_email','status','meal_cap_kobo','loan_rate_7d_pct','loan_rate_14d_pct','loan_rate_30d_pct')) THEN RAISE EXCEPTION 'Unsupported outlet field'; END IF;
 IF EXISTS(SELECT 1 FROM jsonb_each(p_patch) e(key,value) WHERE key NOT IN ('meal_cap_kobo','loan_rate_7d_pct','loan_rate_14d_pct','loan_rate_30d_pct') AND jsonb_typeof(value) NOT IN ('string','null')) THEN RAISE EXCEPTION 'Invalid outlet details'; END IF;
 FOREACH v_key IN ARRAY ARRAY['loan_rate_7d_pct','loan_rate_14d_pct','loan_rate_30d_pct'] LOOP
  IF p_patch ? v_key THEN
   IF jsonb_typeof(p_patch->v_key)<>'number' OR (p_patch->>v_key) !~ '^[0-9]+$' THEN RAISE EXCEPTION 'Enter a whole Pay Later rate from 0 to 100'; END IF;
   IF (p_patch->>v_key)::numeric NOT BETWEEN 0 AND 100 THEN RAISE EXCEPTION 'Enter a whole Pay Later rate from 0 to 100'; END IF;
  END IF;
 END LOOP;
 IF p_patch ? 'name' AND (nullif(trim(p_patch->>'name'),'') IS NULL OR length(p_patch->>'name')>200) THEN RAISE EXCEPTION 'Enter a valid outlet name'; END IF;
 IF p_patch ? 'code' AND (nullif(trim(p_patch->>'code'),'') IS NULL OR length(p_patch->>'code')>50) THEN RAISE EXCEPTION 'Enter a valid outlet code'; END IF;
 IF p_patch ? 'status' AND (p_patch->>'status' IS NULL OR p_patch->>'status' NOT IN ('active','suspended','inactive')) THEN RAISE EXCEPTION 'Invalid outlet status'; END IF;
 IF length(p_patch->>'location')>200 OR length(p_patch->>'address')>500 OR length(p_patch->>'contact_phone')>50 OR length(p_patch->>'contact_email')>254 THEN RAISE EXCEPTION 'Outlet details are too long'; END IF;
 IF p_patch ? 'meal_cap_kobo' THEN
  IF jsonb_typeof(p_patch->'meal_cap_kobo')<>'number' OR (p_patch->>'meal_cap_kobo') !~ '^[0-9]+$' THEN RAISE EXCEPTION 'Enter a valid positive meal cap'; END IF;
  v_cap:=(p_patch->>'meal_cap_kobo')::bigint;
  IF v_cap<=0 OR v_cap>9007199254740991 THEN RAISE EXCEPTION 'Enter a valid positive meal cap'; END IF;
 END IF;
 SELECT * INTO v_old FROM public.outlets WHERE id=p_outlet_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Outlet not found'; END IF;
 UPDATE public.outlets SET
  name=CASE WHEN p_patch ? 'name' THEN trim(p_patch->>'name') ELSE name END,
  code=CASE WHEN p_patch ? 'code' THEN upper(trim(p_patch->>'code')) ELSE code END,
  location=CASE WHEN p_patch ? 'location' THEN nullif(trim(p_patch->>'location'),'') ELSE location END,
  address=CASE WHEN p_patch ? 'address' THEN nullif(trim(p_patch->>'address'),'') ELSE address END,
  contact_phone=CASE WHEN p_patch ? 'contact_phone' THEN nullif(trim(p_patch->>'contact_phone'),'') ELSE contact_phone END,
  contact_email=CASE WHEN p_patch ? 'contact_email' THEN nullif(trim(p_patch->>'contact_email'),'') ELSE contact_email END,
  status=CASE WHEN p_patch ? 'status' THEN p_patch->>'status' ELSE status END,
  meal_cap_kobo=coalesce(v_cap,meal_cap_kobo),
  loan_rate_7d_pct=CASE WHEN p_patch ? 'loan_rate_7d_pct' THEN (p_patch->>'loan_rate_7d_pct')::integer ELSE loan_rate_7d_pct END,
  loan_rate_14d_pct=CASE WHEN p_patch ? 'loan_rate_14d_pct' THEN (p_patch->>'loan_rate_14d_pct')::integer ELSE loan_rate_14d_pct END,
  loan_rate_30d_pct=CASE WHEN p_patch ? 'loan_rate_30d_pct' THEN (p_patch->>'loan_rate_30d_pct')::integer ELSE loan_rate_30d_pct END
 WHERE id=p_outlet_id RETURNING * INTO v_new;
 IF v_old.meal_cap_kobo IS DISTINCT FROM v_new.meal_cap_kobo THEN
  INSERT INTO public.audit_logs(actor_id,action,entity,entity_id,details) VALUES(auth.uid(),'set_meal_cap','outlets',p_outlet_id::text,jsonb_build_object('outlet_id',p_outlet_id,'previous_cap_kobo',v_old.meal_cap_kobo,'new_cap_kobo',v_new.meal_cap_kobo));
 END IF;
 INSERT INTO public.audit_logs(actor_id,action,entity,entity_id,details) VALUES(auth.uid(),'update_outlet','outlets',p_outlet_id::text,p_patch);
 RETURN to_jsonb(v_new);
END; $function$;

REVOKE ALL ON FUNCTION "public"."admin_update_outlet_details"(uuid, jsonb) FROM PUBLIC, "anon";

CREATE OR REPLACE FUNCTION public.apply_loan_repayment (
  p_customer    uuid,
  p_loan_id     uuid,
  p_amount_kobo bigint,
  p_reference   text,
  p_description text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  l record; v_outstanding bigint; v_balance bigint;
  v_prev_limit bigint; v_new_limit bigint; v_adj text; v_total bigint;
BEGIN
  IF p_amount_kobo IS NULL OR p_amount_kobo <= 0 THEN RAISE EXCEPTION 'Invalid repayment amount'; END IF;
  PERFORM public.accrue_loan_overdue(p_loan_id);
  SELECT * INTO l FROM public.loans WHERE id = p_loan_id AND customer_id = p_customer FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Loan not found'; END IF;
  IF l.status NOT IN ('active', 'partially_repaid', 'overdue') THEN RAISE EXCEPTION 'Loan already settled'; END IF;
  v_outstanding := public.loan_outstanding_kobo(l.id);
  IF p_amount_kobo > v_outstanding THEN
    RAISE EXCEPTION 'That is more than you owe. Outstanding balance: ₦%', (v_outstanding / 100.0)::numeric(14,2);
  END IF;

  SELECT balance_kobo INTO v_balance FROM public.wallets WHERE customer_id = p_customer FOR UPDATE;
  IF v_balance IS NULL OR v_balance < p_amount_kobo THEN RAISE EXCEPTION 'Insufficient wallet balance'; END IF;
  UPDATE public.wallets SET balance_kobo = balance_kobo - p_amount_kobo, updated_at = now()
    WHERE customer_id = p_customer RETURNING balance_kobo INTO v_balance;
  INSERT INTO public.wallet_ledger (customer_id, tx_type, amount_kobo, balance_after_kobo, reference, related_loan_id, description)
    VALUES (p_customer, 'debit', -(p_amount_kobo), v_balance, p_reference, l.id, p_description);
  INSERT INTO public.loan_repayments (loan_id, customer_id, amount_kobo, method, status, reference)
    VALUES (l.id, p_customer, p_amount_kobo, 'cash_wallet', 'successful', p_reference);

  v_outstanding := public.loan_outstanding_kobo(l.id);
  IF v_outstanding = 0 THEN
    INSERT INTO public.customer_credit (customer_id, credit_limit_kobo, outstanding_kobo) VALUES (p_customer, 210000, 0)
      ON CONFLICT (customer_id) DO NOTHING;
    SELECT credit_limit_kobo INTO v_prev_limit FROM public.customer_credit WHERE customer_id = p_customer FOR UPDATE;
    IF now() <= l.due_at THEN
      UPDATE public.loans SET status = 'fully_repaid_on_time', settled_at = now() WHERE id = l.id;
      v_new_limit := v_prev_limit * 2; v_adj := 'timely_double';
    ELSE
      UPDATE public.loans SET status = 'fully_repaid_late', settled_at = now() WHERE id = l.id;
      v_new_limit := floor(v_prev_limit::numeric * 0.70)::bigint; v_adj := 'untimely_reduce';
    END IF;
    UPDATE public.customer_credit SET credit_limit_kobo = v_new_limit, updated_at = now() WHERE customer_id = p_customer;
    INSERT INTO public.credit_limit_history (customer_id, previous_limit_kobo, new_limit_kobo, adjustment_type, trigger_loan_id, notes)
      VALUES (p_customer, v_prev_limit, v_new_limit, v_adj, l.id, CASE WHEN v_adj = 'timely_double' THEN 'Timely full repayment: limit doubled' ELSE 'Late full repayment: limit reduced by exactly 30%' END);
    INSERT INTO public.notifications (customer_id, title, body)
      VALUES (p_customer, 'Loan settled', CASE WHEN v_adj = 'timely_double' THEN 'Loan settled on time. Your credit limit doubled to ₦' || (v_new_limit / 100.0)::text ELSE 'Loan settled late. Your credit limit is now ₦' || (v_new_limit / 100.0)::text END);
  ELSE
    UPDATE public.loans SET status = CASE WHEN now() > l.due_at THEN 'overdue' ELSE 'partially_repaid' END WHERE id = l.id;
    INSERT INTO public.notifications (customer_id, title, body)
      VALUES (p_customer, 'Repayment received', '₦' || (p_amount_kobo / 100.0)::text || ' applied. Outstanding: ₦' || (v_outstanding / 100.0)::text);
  END IF;

  v_total := public.refresh_customer_outstanding(p_customer);
  RETURN jsonb_build_object('reference', p_reference, 'loan_id', l.id, 'amount_kobo', p_amount_kobo,
    'outstanding_kobo', v_outstanding, 'total_outstanding_kobo', v_total,
    'status', CASE WHEN v_outstanding = 0 THEN v_adj ELSE 'partially_repaid' END);
END; $function$;

CREATE OR REPLACE FUNCTION public.apply_outlet_transfer (
  p_to_outlet_id uuid,
  p_fee_method   text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_customer uuid := auth.uid();
  v_from uuid;
  v_fee bigint;
  v_this_month int;
  v_ref text;
  v_balance bigint;
  v_avail bigint;
  v_locked bigint;
  v_transferable bigint;
BEGIN PERFORM public.require_active_user();
  IF v_customer IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  IF p_fee_method NOT IN ('cash','tokens') THEN RAISE EXCEPTION 'Choose one payment method: cash or tokens'; END IF;
  SELECT outlet_id INTO v_from FROM public.profiles WHERE id = v_customer;
  IF v_from = p_to_outlet_id THEN RAISE EXCEPTION 'You are already assigned to that outlet'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.outlets WHERE id = p_to_outlet_id AND status = 'active') THEN RAISE EXCEPTION 'Destination outlet is not active'; END IF;

  v_this_month := (
    SELECT count(*) FROM public.outlet_transfer_applications
    WHERE customer_id = v_customer
      AND (created_at AT TIME ZONE 'Africa/Lagos')::date >= date_trunc('month', (now() AT TIME ZONE 'Africa/Lagos')::date)
      AND status <> 'withdrawn'
  );
  IF v_this_month >= 1 THEN RAISE EXCEPTION 'You can submit only one outlet-transfer application per month'; END IF;

  v_fee := COALESCE((public.get_config('outlet_transfer_fee') ->> (CASE p_fee_method WHEN 'cash' THEN 'cash_kobo' ELSE 'tokens' END))::bigint, 0);

  IF p_fee_method = 'cash' THEN
    SELECT balance_kobo INTO v_balance FROM public.wallets WHERE customer_id = v_customer FOR UPDATE;
    IF v_balance < v_fee THEN RAISE EXCEPTION 'Insufficient wallet balance for the ₦500 fee'; END IF;
    UPDATE public.wallets SET balance_kobo = balance_kobo - v_fee, updated_at = now()
      WHERE customer_id = v_customer RETURNING balance_kobo INTO v_balance;
    INSERT INTO public.wallet_ledger (customer_id, tx_type, amount_kobo, balance_after_kobo, reference, description)
      VALUES (v_customer, 'fee', -v_fee, v_balance, 'OTF-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10)), 'Outlet transfer application fee');
  ELSE
    SELECT available_tokens, locked_tokens, transferable_tokens
      INTO v_avail, v_locked, v_transferable
    FROM public.token_accounts
    WHERE customer_id = v_customer
    FOR UPDATE;
    IF v_transferable < v_fee THEN
      RAISE EXCEPTION 'Welcome tokens cannot pay an outlet-transfer fee; use earned or purchased tokens';
    END IF;
    UPDATE public.token_accounts SET available_tokens = available_tokens - v_fee, updated_at = now()
      WHERE customer_id = v_customer RETURNING available_tokens, locked_tokens INTO v_avail, v_locked;
    INSERT INTO public.token_ledger (customer_id, tx_type, amount, to_available, available_after, locked_after, reference, description)
      VALUES (v_customer, 'spend', v_fee, -v_fee, v_avail, v_locked, 'OTF-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10)), 'Outlet transfer application fee');
  END IF;

  v_ref := 'OTA-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10));
  INSERT INTO public.outlet_transfer_applications (customer_id, from_outlet_id, to_outlet_id, fee_method, fee_amount, status, reference)
    VALUES (v_customer, v_from, p_to_outlet_id, p_fee_method, v_fee, 'submitted', v_ref);

  INSERT INTO public.notifications (customer_id, title, body)
    VALUES (v_customer, 'Transfer application submitted', 'Application ' || v_ref || ' is awaiting headquarters review. The fee is non-refundable once submitted.');

  RETURN jsonb_build_object('reference', v_ref, 'fee', v_fee, 'fee_method', p_fee_method);
END;
$function$;

CREATE OR REPLACE FUNCTION public.apply_wallet_funding (
  p_customer_id uuid,
  p_amount_kobo bigint,
  p_reference   text
)
  RETURNS boolean
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_balance bigint; v_left bigint; v_out bigint; v_take bigint; v_n integer := 0; r record;
BEGIN
  IF p_amount_kobo IS NULL OR p_amount_kobo <= 0 THEN RAISE EXCEPTION 'Invalid amount'; END IF;
  IF EXISTS (SELECT 1 FROM public.wallet_ledger WHERE reference = p_reference AND tx_type = 'funding') THEN
    RETURN false; -- already applied (idempotent)
  END IF;
  UPDATE public.wallets SET balance_kobo = balance_kobo + p_amount_kobo, updated_at = now()
    WHERE customer_id = p_customer_id RETURNING balance_kobo INTO v_balance;
  IF NOT FOUND THEN RAISE EXCEPTION 'Wallet not found'; END IF;
  INSERT INTO public.wallet_ledger (customer_id, tx_type, amount_kobo, balance_after_kobo, reference, description)
    VALUES (p_customer_id, 'funding', p_amount_kobo, v_balance, p_reference, 'Wallet funding via Paystack');
  INSERT INTO public.notifications (customer_id, title, body)
    VALUES (p_customer_id, 'Wallet funded', '₦' || (p_amount_kobo / 100.0)::text || ' added to your wallet. Ref ' || p_reference);

  v_left := p_amount_kobo;
  FOR r IN SELECT id FROM public.loans
    WHERE customer_id = p_customer_id AND status IN ('active', 'partially_repaid', 'overdue')
    ORDER BY due_at, created_at LOOP
    EXIT WHEN v_left <= 0;
    PERFORM public.accrue_loan_overdue(r.id);
    v_out := public.loan_outstanding_kobo(r.id);
    v_take := least(v_left, v_out);
    IF v_take > 0 THEN
      v_n := v_n + 1;
      PERFORM public.apply_loan_repayment(p_customer_id, r.id, v_take, 'AUTO-' || p_reference || '-' || v_n,
        'Automatic Pay Later repayment from wallet funding');
      v_left := v_left - v_take;
    END IF;
  END LOOP;
  RETURN true;
END; $function$;

CREATE OR REPLACE FUNCTION public.apply_wallet_refund (
  p_customer_id uuid,
  p_amount_kobo bigint,
  p_reference   text,
  p_order_id    uuid
)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
declare
  v_balance bigint;
begin
  update public.wallets set balance_kobo = balance_kobo + p_amount_kobo, updated_at = now()
    where customer_id = p_customer_id returning balance_kobo into v_balance;
  if not found then raise exception 'Wallet not found'; end if;
  insert into public.wallet_ledger (customer_id, tx_type, amount_kobo, balance_after_kobo, reference, related_order_id, description)
    values (p_customer_id, 'refund', p_amount_kobo, v_balance, p_reference, p_order_id, 'Order cancelled — wallet refund');
end;
$function$;

CREATE OR REPLACE FUNCTION public.assign_profile_codes()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_candidate text; v_found boolean;
BEGIN
  -- Serialize allocation until commit; existing unique indexes remain the final guard.
  PERFORM pg_advisory_xact_lock(78461021);
  IF NEW.customer_code IS NULL OR NEW.customer_code !~ '^CD[0-9]{6}$' THEN
    v_found := false;
    FOR i IN 1..1000 LOOP
      v_candidate := 'CD' || lpad(floor(random() * 1000000)::integer::text, 6, '0');
      IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE customer_code = v_candidate) THEN
        NEW.customer_code := v_candidate; v_found := true; EXIT;
      END IF;
    END LOOP;
    IF NOT v_found THEN RAISE EXCEPTION 'Unable to allocate a unique customer ID'; END IF;
  END IF;
  IF NEW.referral_code IS NULL OR NEW.referral_code !~ '^CD[0-9]{6}$' THEN
    v_found := false;
    FOR i IN 1..1000 LOOP
      v_candidate := 'CD' || lpad(floor(random() * 1000000)::integer::text, 6, '0');
      IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE referral_code = v_candidate) THEN
        NEW.referral_code := v_candidate; v_found := true; EXIT;
      END IF;
    END LOOP;
    IF NOT v_found THEN RAISE EXCEPTION 'Unable to allocate a unique referral code'; END IF;
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.can_read_dashboard_message (
  p_message_id uuid
)
  RETURNS boolean
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.dashboard_messages m
    WHERE m.id = p_message_id
      AND (
        public.is_central_admin()
        OR m.sender_id = auth.uid()
        OR (m.recipient_scope = 'all_outlets' AND public.my_outlet_id() IS NOT NULL AND public.is_outlet_staff(public.my_outlet_id()))
        OR (m.recipient_scope = 'outlet' AND m.target_outlet_id = public.my_outlet_id() AND public.is_outlet_staff(m.target_outlet_id))
      )
  )
$function$;

CREATE OR REPLACE FUNCTION public.cancel_order (
  p_order_id uuid
)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE o record; v_avail bigint; v_locked bigint;
BEGIN PERFORM public.require_active_user();
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
 SELECT * INTO o FROM public.orders WHERE id=p_order_id FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;
 IF NOT public.is_outlet_staff(o.outlet_id) AND NOT public.is_central_admin() THEN RAISE EXCEPTION 'Forbidden: not staff of this outlet'; END IF;
 IF o.status <> 'confirmed' THEN RAISE EXCEPTION 'Only confirmed orders can be cancelled'; END IF;
 UPDATE public.orders SET status='cancelled' WHERE id=p_order_id;
 IF o.payment_method IN ('cash_wallet','card') THEN
  PERFORM public.apply_wallet_refund(o.customer_id,o.total_kobo,'REFUND-'||upper(left(replace(gen_random_uuid()::text,'-',''),10)),o.id);
 ELSIF o.payment_method='tokens' THEN
  UPDATE public.token_accounts SET available_tokens=available_tokens+o.tokens_used,updated_at=now() WHERE customer_id=o.customer_id RETURNING available_tokens,locked_tokens INTO v_avail,v_locked;
  INSERT INTO public.token_ledger(customer_id,tx_type,amount,to_available,available_after,locked_after,reference,description) VALUES(o.customer_id,'reversal',o.tokens_used,o.tokens_used,v_avail,v_locked,'REVT-'||upper(left(replace(gen_random_uuid()::text,'-',''),10)),'Order cancelled — tokens returned');
 ELSIF o.payment_method='subscription_entitlement' THEN
  UPDATE public.meal_entitlements SET redeemed=greatest(redeemed-1,0) WHERE subscription_id=o.subscription_id AND service_date=(o.created_at AT TIME ZONE 'Africa/Lagos')::date;
 ELSIF o.payment_method='food_credit' AND o.loan_id IS NOT NULL THEN
  UPDATE public.loans SET status='cancelled' WHERE id=o.loan_id AND status='active';
  UPDATE public.customer_credit SET outstanding_kobo=greatest(outstanding_kobo-(SELECT total_due_kobo FROM public.loans WHERE id=o.loan_id),0) WHERE customer_id=o.customer_id;
 END IF;
 INSERT INTO public.audit_logs(actor_id,action,entity,entity_id) VALUES(auth.uid(),'cancel_order','orders',p_order_id::text);
END; $function$;

CREATE OR REPLACE FUNCTION public.claim_daily_checkin()
  RETURNS json
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
declare
  v_uid uuid := auth.uid();
  v_today date := (now() at time zone 'Africa/Lagos')::date;
  v_prev public.daily_checkins;
  v_streak int;
  v_spin int;
  v_bonus int := 0;
  v_total int;
  v_avail bigint;
  v_locked bigint;
BEGIN PERFORM public.require_active_user();
  if v_uid is null then raise exception 'Sign in required'; end if;
  if not exists (select 1 from public.profiles where id = v_uid) then raise exception 'Profile not found'; end if;

  perform 1 from public.token_accounts where customer_id = v_uid for update;
  if not found then raise exception 'Token account not found'; end if;

  if exists (select 1 from public.daily_checkins where customer_id = v_uid and checkin_date = v_today) then
    raise exception 'Already checked in today — come back tomorrow!';
  end if;

  select * into v_prev from public.daily_checkins where customer_id = v_uid order by checkin_date desc limit 1;
  v_streak := case when v_prev.checkin_date = v_today - 1 then v_prev.streak + 1 else 1 end;
  v_spin := 1 + floor(random() * 20)::int;
  if v_streak % 30 = 0 then v_bonus := 200;
  elsif v_streak % 7 = 0 then v_bonus := 50;
  elsif v_streak = 3 then v_bonus := 20;
  end if;
  v_total := v_spin + v_bonus;

  insert into public.daily_checkins (customer_id, checkin_date, streak, spin_tokens, bonus_tokens)
    values (v_uid, v_today, v_streak, v_spin, v_bonus);

  update public.token_accounts set available_tokens = available_tokens + v_total, updated_at = now()
    where customer_id = v_uid returning available_tokens, locked_tokens into v_avail, v_locked;

  insert into public.token_ledger (customer_id, tx_type, amount, to_available, available_after, locked_after, reference, description)
    values (v_uid, 'reward', v_total, v_total, v_avail, v_locked,
      'DAILY-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10)),
      'Daily check-in: ' || v_spin || ' spin tokens' || case when v_bonus > 0 then ' + ' || v_bonus || ' streak bonus' else '' end);

  return json_build_object('streak', v_streak, 'spin', v_spin, 'bonus', v_bonus, 'total', v_total);
end;
$function$;

CREATE OR REPLACE FUNCTION public.consume_request_budget (
  p_key_hash       text,
  p_limit          integer,
  p_window_seconds integer
)
  RETURNS boolean
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_allowed boolean;
BEGIN
  IF p_limit NOT BETWEEN 1 AND 10000 OR p_window_seconds NOT BETWEEN 1 AND 86400 THEN RAISE EXCEPTION 'Invalid rate limit'; END IF;
  INSERT INTO public.request_rate_limits(key_hash,requests) VALUES(p_key_hash,1)
  ON CONFLICT(key_hash) DO UPDATE SET
    requests=CASE WHEN request_rate_limits.window_started_at<=now()-make_interval(secs=>p_window_seconds) THEN 1 ELSE request_rate_limits.requests+1 END,
    window_started_at=CASE WHEN request_rate_limits.window_started_at<=now()-make_interval(secs=>p_window_seconds) THEN now() ELSE request_rate_limits.window_started_at END
  WHERE request_rate_limits.window_started_at<=now()-make_interval(secs=>p_window_seconds) OR request_rate_limits.requests<p_limit
  RETURNING true INTO v_allowed;
  DELETE FROM public.request_rate_limits WHERE window_started_at<now()-interval '2 days';
  RETURN coalesce(v_allowed,false);
END; $function$;

CREATE OR REPLACE FUNCTION public.consume_telegram_link_code (
  p_code_hash text
)
  RETURNS uuid
  LANGUAGE sql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  UPDATE public.telegram_link_codes
     SET used_at = now()
   WHERE code_hash = p_code_hash AND used_at IS NULL AND expires_at > now()
  RETURNING outlet_id;
$function$;

CREATE OR REPLACE FUNCTION public.credit_purchased_tokens (
  p_customer  uuid,
  p_amount    bigint,
  p_reference text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_available bigint;
  v_locked bigint;
BEGIN
  IF p_customer IS NULL OR p_amount IS NULL OR p_amount <= 0 THEN RAISE EXCEPTION 'Invalid purchased-token credit'; END IF;
  IF p_reference IS NULL OR btrim(p_reference) = '' OR length(btrim(p_reference)) > 100 THEN RAISE EXCEPTION 'A valid purchase reference is required'; END IF;
  IF EXISTS (SELECT 1 FROM public.token_ledger WHERE tx_type = 'purchase' AND reference = btrim(p_reference)) THEN
    SELECT available_tokens, locked_tokens INTO v_available, v_locked FROM public.token_accounts WHERE customer_id = p_customer;
    RETURN jsonb_build_object('applied', false, 'available_tokens', v_available, 'locked_tokens', v_locked, 'reference', btrim(p_reference));
  END IF;
  UPDATE public.token_accounts
  SET available_tokens = available_tokens + p_amount, updated_at = now()
  WHERE customer_id = p_customer
  RETURNING available_tokens, locked_tokens INTO v_available, v_locked;
  IF NOT FOUND THEN RAISE EXCEPTION 'Token account not found'; END IF;
  INSERT INTO public.token_ledger (customer_id, tx_type, amount, to_available, available_after, locked_after, reference, description)
    VALUES (p_customer, 'purchase', p_amount, p_amount, v_available, v_locked, btrim(p_reference), 'Purchased Campus Delight tokens');
  RETURN jsonb_build_object('applied', true, 'available_tokens', v_available, 'locked_tokens', v_locked, 'reference', btrim(p_reference));
END;
$function$;

CREATE OR REPLACE FUNCTION public.customer_loan_restrictions()
  RETURNS jsonb
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
 SELECT jsonb_build_object(
 'hasOverdue', EXISTS(SELECT 1 FROM public.loans l WHERE l.customer_id=auth.uid() AND l.status IN ('active','partially_repaid','overdue') AND l.due_at<now()),
 'orderingLocked', EXISTS(SELECT 1 FROM public.loans l LEFT JOIN public.loan_restriction_exceptions e ON e.loan_id=l.id WHERE l.customer_id=auth.uid() AND l.status IN ('active','partially_repaid','overdue') AND l.due_at<=now()-interval '3 days' AND NOT coalesce(e.ordering_restored,false)),
 'transfersFrozen', EXISTS(SELECT 1 FROM public.loans l LEFT JOIN public.loan_restriction_exceptions e ON e.loan_id=l.id WHERE l.customer_id=auth.uid() AND l.status IN ('active','partially_repaid','overdue') AND l.due_at<now() AND NOT coalesce(e.transfers_restored,false))
 );
$function$;

CREATE OR REPLACE FUNCTION public.due_loan_reminders()
  RETURNS TABLE (
    loan_id       uuid,
    customer_id   uuid,
    email         text,
    full_name     text,
    gender        text,
    outlet_name   text,
    item_summary  text,
    due_at        timestamp with time zone,
    days_left     integer,
    balance_kobo  bigint,
    reminder_date date
  )
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  WITH today AS (SELECT (now() AT TIME ZONE 'Africa/Lagos')::date AS d)
  SELECT l.id, l.customer_id, p.email, p.full_name, p.gender, o.name, l.item_summary, l.due_at,
         ((l.due_at AT TIME ZONE 'Africa/Lagos')::date - t.d)::integer,
         greatest(l.total_due_kobo + l.overdue_kobo - coalesce((
           SELECT sum(r.amount_kobo) FROM public.loan_repayments r
           WHERE r.loan_id = l.id AND r.status = 'successful'), 0), 0)::bigint,
         t.d
  FROM public.loans l
  CROSS JOIN today t
  JOIN public.profiles p ON p.id = l.customer_id
  LEFT JOIN public.outlets o ON o.id = l.outlet_id
  WHERE l.status IN ('active', 'partially_repaid')
    AND ((l.due_at AT TIME ZONE 'Africa/Lagos')::date - t.d) BETWEEN 0 AND 3
    AND p.email IS NOT NULL AND p.is_active
    AND NOT EXISTS (SELECT 1 FROM public.loan_reminder_sends s WHERE s.loan_id = l.id AND s.reminder_date = t.d)
    AND l.total_due_kobo + l.overdue_kobo > coalesce((
           SELECT sum(r.amount_kobo) FROM public.loan_repayments r
           WHERE r.loan_id = l.id AND r.status = 'successful'), 0)
  ORDER BY l.due_at
  LIMIT 500;
$function$;

CREATE OR REPLACE FUNCTION public.enforce_overdue_order_lock()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN
 IF NEW.payment_method='subscription_entitlement' THEN RETURN NEW; END IF;
 IF EXISTS(SELECT 1 FROM public.loans l LEFT JOIN public.loan_restriction_exceptions e ON e.loan_id=l.id WHERE l.customer_id=NEW.customer_id AND l.status IN ('active','partially_repaid','overdue') AND l.due_at<=now()-interval '3 days' AND NOT coalesce(e.ordering_restored,false)) THEN RAISE EXCEPTION 'Ordering is paused due to overdue debt. Meal subscriptions still work; repay your loan or contact headquarters.'; END IF;
 IF NEW.payment_method='food_credit' AND EXISTS(SELECT 1 FROM public.loans l WHERE l.customer_id=NEW.customer_id AND l.status IN ('active','partially_repaid','overdue') AND l.due_at<now()) THEN RAISE EXCEPTION 'Pay Later is unavailable while a loan is overdue. Repay it first.'; END IF;
 RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.freeze_transfers_for_overdue_loans()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN
 IF EXISTS(SELECT 1 FROM public.loans l LEFT JOIN public.loan_restriction_exceptions e ON e.loan_id=l.id WHERE l.customer_id=NEW.sender_id AND l.status IN ('active','partially_repaid','overdue') AND l.due_at<now() AND NOT coalesce(e.transfers_restored,false)) THEN RAISE EXCEPTION 'Token transfers are frozen due to overdue debt. Repay your loan or contact headquarters.'; END IF;
 RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.fulfill_order (
  p_order_id uuid
)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
declare
  v_outlet uuid;
BEGIN PERFORM public.require_active_user();
  if auth.uid() is null then raise exception 'Not authenticated'; end if;
  select outlet_id into v_outlet from public.orders where id = p_order_id;
  if not found then raise exception 'Order not found'; end if;
  if not public.is_outlet_staff(v_outlet) and not public.is_central_admin() then
    raise exception 'Forbidden: not staff of this outlet';
  end if;
  update public.orders set status = 'fulfilled', fulfilled_at = now()
    where id = p_order_id and status = 'confirmed';
  if not found then raise exception 'Order is not in a confirmable state'; end if;
  insert into public.audit_logs (actor_id, action, entity, entity_id)
    values (auth.uid(), 'fulfill_order', 'orders', p_order_id::text);
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_config (
  _key text
)
  RETURNS jsonb
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  select value from public.system_config where key = _key
$function$;

CREATE OR REPLACE FUNCTION public.guard_outlet_loan_rates()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN
 IF (NEW.loan_rate_7d_pct,NEW.loan_rate_14d_pct,NEW.loan_rate_30d_pct) IS DISTINCT FROM
    (OLD.loan_rate_7d_pct,OLD.loan_rate_14d_pct,OLD.loan_rate_30d_pct) THEN
  PERFORM public.require_active_user();
  IF auth.uid() IS NULL OR NOT coalesce(public.is_central_admin(),false) THEN
   RAISE EXCEPTION 'Forbidden: central administrators only';
  END IF;
  INSERT INTO public.audit_logs(actor_id,action,entity,entity_id,details) VALUES(
   auth.uid(),'set_pay_later_rates','outlets',NEW.id::text,
   jsonb_build_object('previous_rates',jsonb_build_object('7',OLD.loan_rate_7d_pct,'14',OLD.loan_rate_14d_pct,'30',OLD.loan_rate_30d_pct),
                     'new_rates',jsonb_build_object('7',NEW.loan_rate_7d_pct,'14',NEW.loan_rate_14d_pct,'30',NEW.loan_rate_30d_pct)));
 END IF;
 RETURN NEW;
END; $function$;

REVOKE ALL ON FUNCTION "public"."guard_outlet_loan_rates"() FROM PUBLIC, "anon", "authenticated";

CREATE OR REPLACE FUNCTION public.handle_new_user()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_outlet uuid; v_referrer uuid; v_gender text; v_dob date;
BEGIN
  v_outlet := nullif(new.raw_user_meta_data->>'outlet_id', '')::uuid;
  IF v_outlet IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.outlets WHERE id = v_outlet AND status = 'active') THEN v_outlet := null; END IF;
  v_gender := lower(nullif(new.raw_user_meta_data->>'gender', ''));
  IF v_gender NOT IN ('male','female') THEN v_gender := null; END IF;
  BEGIN v_dob := nullif(new.raw_user_meta_data->>'date_of_birth', '')::date;
  EXCEPTION WHEN OTHERS THEN v_dob := null; END;
  INSERT INTO public.profiles (id, full_name, email, phone, outlet_id, customer_code, referral_code, gender, date_of_birth)
  VALUES (new.id, coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)), new.email,
    nullif(new.raw_user_meta_data->>'phone', ''), v_outlet, '', '', v_gender, v_dob);
  INSERT INTO public.user_roles (user_id, role) VALUES (new.id, 'customer');
  INSERT INTO public.wallets (customer_id) VALUES (new.id);
  INSERT INTO public.token_accounts (customer_id) VALUES (new.id);
  UPDATE public.token_accounts SET available_tokens = 2000 WHERE customer_id = new.id;
  INSERT INTO public.token_ledger (customer_id, tx_type, amount, to_available, available_after, locked_after, reference, description)
  VALUES (new.id, 'welcome', 2000, 2000, 2000, 0, 'WELCOME-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10)), 'Welcome allocation: 2,000 Campus Delight tokens');
  v_referrer := (SELECT r.id FROM public.profiles r WHERE r.referral_code = upper(btrim(coalesce(new.raw_user_meta_data->>'referral_code', ''))) AND r.id <> new.id LIMIT 1);
  IF v_referrer IS NOT NULL THEN PERFORM public.lock_referral_reward(v_referrer, new.id); END IF;
  RETURN new;
END;
$function$;

CREATE OR REPLACE FUNCTION public.has_role (
  _user_id uuid,
  _role    public.app_role
)
  RETURNS boolean
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  SELECT public.is_active_user() AND (_user_id=auth.uid() OR public.is_central_admin())
    AND EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=_user_id AND role=_role)
$function$;

CREATE OR REPLACE FUNCTION public.is_active_user()
  RETURNS boolean
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  SELECT EXISTS(SELECT 1 FROM public.profiles WHERE id=auth.uid() AND is_active)
$function$;

CREATE OR REPLACE FUNCTION public.is_central_admin()
  RETURNS boolean
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  SELECT public.is_active_user() AND EXISTS(SELECT 1 FROM public.user_roles WHERE user_id=auth.uid() AND role='central_admin')
$function$;

CREATE OR REPLACE FUNCTION public.is_outlet_manager (
  _outlet_id uuid
)
  RETURNS boolean
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  SELECT public.is_active_user() AND EXISTS(SELECT 1 FROM public.outlet_staff
    WHERE user_id=auth.uid() AND outlet_id=_outlet_id AND staff_role='outlet_manager' AND status='active')
$function$;

CREATE OR REPLACE FUNCTION public.is_outlet_staff (
  _outlet_id uuid
)
  RETURNS boolean
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  SELECT public.is_active_user() AND EXISTS(SELECT 1 FROM public.outlet_staff
    WHERE user_id=auth.uid() AND outlet_id=_outlet_id AND status='active')
$function$;

CREATE OR REPLACE FUNCTION public.issue_sms_otp (
  p_customer uuid
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_phone text; v_code text; v_id uuid;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended(p_customer::text, 9217));
  SELECT phone INTO v_phone FROM public.profiles WHERE id = p_customer AND is_active = true FOR UPDATE;
  IF NOT FOUND OR v_phone IS NULL THEN RAISE EXCEPTION 'Add a valid phone number to your profile first'; END IF;
  IF EXISTS (SELECT 1 FROM public.otp_codes WHERE customer_id = p_customer AND created_at > now() - interval '60 seconds') THEN RAISE EXCEPTION 'Please wait 60 seconds before requesting another code'; END IF;
  v_code := lpad((('x' || encode(extensions.gen_random_bytes(4), 'hex'))::bit(32)::bigint % 100000)::text, 5, '0');
  UPDATE public.otp_codes SET consumed = true WHERE customer_id = p_customer AND consumed = false;
  INSERT INTO public.otp_codes(customer_id, code_hash, purpose, expires_at, phone)
  VALUES (p_customer, encode(sha256(convert_to(v_code || ':' || p_customer::text, 'utf8')), 'hex'), 'food_credit', now() + interval '5 minutes', v_phone) RETURNING id INTO v_id;
  RETURN jsonb_build_object('code', v_code, 'id', v_id, 'phone', v_phone);
END;
$function$;

CREATE OR REPLACE FUNCTION public.loan_outstanding_kobo (
  p_loan_id uuid
)
  RETURNS bigint
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  SELECT greatest(l.total_due_kobo + l.overdue_kobo - coalesce((
    SELECT sum(r.amount_kobo) FROM public.loan_repayments r WHERE r.loan_id = l.id AND r.status = 'successful'), 0), 0)::bigint
  FROM public.loans l WHERE l.id = p_loan_id;
$function$;

CREATE OR REPLACE FUNCTION public.lock_referral_reward (
  p_referrer_id uuid,
  p_referred_id uuid
)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
declare
  v_reward bigint;
  v_avail bigint; v_locked bigint;
begin
  if p_referrer_id = p_referred_id then return; end if;
  if exists (select 1 from public.referrals where referred_id = p_referred_id) then return; end if; -- no duplicate rewards
  select coalesce((value->>'reward_tokens')::bigint, 100) into v_reward from public.system_config where key = 'referral';
  insert into public.referrals (referrer_id, referred_id, status, locked_tokens)
    values (p_referrer_id, p_referred_id, 'locked', v_reward);
  select available_tokens, locked_tokens into v_avail, v_locked
    from public.token_accounts where customer_id = p_referrer_id for update;
  update public.token_accounts set locked_tokens = locked_tokens + v_reward, updated_at = now()
    where customer_id = p_referrer_id;
  insert into public.token_ledger (customer_id, tx_type, amount, to_available, to_locked, available_after, locked_after, reference, related_customer_id, description)
    values (p_referrer_id, 'referral_locked', v_reward, 0, v_reward, v_avail, v_locked + v_reward,
      'REF-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10)), p_referred_id,
      'Referral reward locked: ' || v_reward || ' tokens');
  insert into public.notifications (customer_id, title, body)
    values (p_referrer_id, 'Referral registered', 'Your referral registered. ' || v_reward || ' tokens are locked until their first order.');
end;
$function$;

CREATE OR REPLACE FUNCTION public.my_outlet_id()
  RETURNS uuid
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  SELECT COALESCE(
    (
      SELECT os.outlet_id
      FROM public.outlet_staff os
      WHERE os.user_id = auth.uid()
        AND os.status = 'active'
      ORDER BY CASE WHEN os.staff_role = 'outlet_manager' THEN 0 ELSE 1 END, os.id
      LIMIT 1
    ),
    (
      SELECT p.outlet_id
      FROM public.profiles p
      WHERE p.id = auth.uid()
    )
  )
$function$;

CREATE OR REPLACE FUNCTION public.my_profile_outlet_id()
  RETURNS uuid
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  SELECT p.outlet_id FROM public.profiles p WHERE p.id = auth.uid()
$function$;

CREATE OR REPLACE FUNCTION public.normalize_and_validate_auth_email()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_local text;
  v_domain text;
  v_blocked_domains text[] := ARRAY[
    '10minutemail.com', '10minutemail.net', 'dispostable.com',
    'emailondeck.com', 'fakemail.net', 'getnada.com',
    'guerrillamail.com', 'guerrillamail.net', 'guerrillamail.org',
    'grr.la', 'maildrop.cc', 'mailinator.com', 'mailnesia.com',
    'minuteinbox.com', 'moakt.com', 'sharklasers.com', 'temp-mail.io',
    'temp-mail.org', 'tempmail.com', 'tempmail.net', 'throwawaymail.com',
    'trashmail.com', 'trashmail.me', 'yopmail.com'
  ];
BEGIN
  IF NEW.email IS NULL THEN
    RETURN NEW;
  END IF;

  NEW.email := lower(btrim(NEW.email));
  v_domain := split_part(NEW.email, '@', 2);

  IF v_domain IN ('gmail.com', 'googlemail.com') THEN
    v_local := split_part(split_part(NEW.email, '@', 1), '+', 1);
    NEW.email := replace(v_local, '.', '') || '@gmail.com';
    v_domain := 'gmail.com';
  END IF;

  IF v_domain = ANY(v_blocked_domains) OR EXISTS (
    SELECT 1
    FROM unnest(v_blocked_domains) AS blocked(domain)
    WHERE v_domain LIKE '%.' || blocked.domain
  ) THEN
    RAISE EXCEPTION 'Temporary email addresses are not accepted';
  END IF;

  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.normalize_nigerian_phone (
  p_phone text
)
  RETURNS text
  LANGUAGE plpgsql
  IMMUTABLE
  AS $function$
DECLARE
  v_phone text;
BEGIN
  IF p_phone IS NULL OR btrim(p_phone) = '' THEN
    RETURN NULL;
  END IF;
  v_phone := regexp_replace(btrim(p_phone), '[[:space:]().-]', '', 'g');
  IF v_phone ~ '^0[0-9]{10}$' THEN
    RETURN '+234' || substr(v_phone, 2);
  END IF;
  IF v_phone ~ '^234[0-9]{10}$' THEN
    RETURN '+' || v_phone;
  END IF;
  IF v_phone ~ '^\+234[0-9]{10}$' THEN
    RETURN v_phone;
  END IF;
  IF v_phone ~ '^\+[1-9][0-9]{7,14}$' THEN
    RETURN v_phone;
  END IF;
  RAISE EXCEPTION 'Phone number must be a valid Nigerian or international E.164 number';
END;
$function$;

CREATE OR REPLACE FUNCTION public.normalize_profile_phone()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN
  NEW.phone := public.normalize_nigerian_phone(NEW.phone);
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.overdue_loan_warnings()
  RETURNS TABLE (
    loan_id        uuid,
    customer_id    uuid,
    email          text,
    full_name      text,
    outlet_name    text,
    item_summary   text,
    due_at         timestamp with time zone,
    overdue_day    integer,
    total_due_kobo bigint,
    overdue_kobo   bigint,
    balance_kobo   bigint
  )
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
 SELECT l.id,l.customer_id,p.email,p.full_name,o.name,l.item_summary,l.due_at,floor(extract(epoch FROM(now()-l.due_at))/86400)::integer,l.total_due_kobo,l.overdue_kobo,public.loan_outstanding_kobo(l.id)
 FROM public.loans l JOIN public.profiles p ON p.id=l.customer_id LEFT JOIN public.outlets o ON o.id=l.outlet_id
 WHERE l.status IN ('active','partially_repaid','overdue') AND floor(extract(epoch FROM(now()-l.due_at))/86400) BETWEEN 1 AND 2 AND p.email IS NOT NULL AND p.is_active AND public.loan_outstanding_kobo(l.id)>0;
$function$;

CREATE OR REPLACE FUNCTION public.pay_subscription_from_wallet (
  p_customer_id     uuid,
  p_subscription_id uuid,
  p_price_kobo      bigint
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  s record;
  v_outlet uuid;
  v_price bigint;
  v_balance bigint;
  v_reference text;
BEGIN
  SELECT outlet_id INTO v_outlet FROM public.profiles WHERE id = p_customer_id AND is_active FOR SHARE;
  IF NOT FOUND OR v_outlet IS NULL THEN RAISE EXCEPTION 'An active account with an assigned outlet is required'; END IF;
  SELECT * INTO s FROM public.subscriptions WHERE id = p_subscription_id AND customer_id = p_customer_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Subscription not found for your account'; END IF;
  -- A repeated request returns the original committed debit, without charging again.
  IF s.status = 'active' AND s.payment_reference LIKE 'CDWS-%' THEN
    SELECT balance_after_kobo INTO v_balance FROM public.wallet_ledger
      WHERE customer_id = p_customer_id AND reference = s.payment_reference AND tx_type = 'debit';
    IF NOT FOUND THEN RAISE EXCEPTION 'Subscription payment record is missing'; END IF;
    RETURN jsonb_build_object('reference', s.payment_reference, 'balanceKobo', v_balance, 'already', true);
  END IF;
  IF s.status NOT IN ('awaiting_payment', 'renewal_pending') THEN RAISE EXCEPTION 'Subscription is not awaiting payment'; END IF;
  IF s.outlet_id IS DISTINCT FROM v_outlet THEN RAISE EXCEPTION 'Subscription is not at your assigned outlet'; END IF;
  SELECT price_kobo INTO v_price FROM public.outlet_plan_prices
    WHERE outlet_id = v_outlet AND plan = s.plan AND tier = s.tier AND is_active FOR SHARE;
  IF NOT FOUND OR v_price <= 0 THEN RAISE EXCEPTION 'This plan is not available at your outlet'; END IF;
  IF p_price_kobo IS DISTINCT FROM v_price THEN RAISE EXCEPTION 'Plan price changed. Refresh and try again'; END IF;
  SELECT balance_kobo INTO v_balance FROM public.wallets WHERE customer_id = p_customer_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Wallet not found'; END IF;
  IF v_balance < v_price THEN RAISE EXCEPTION 'Insufficient wallet balance. Top up your wallet'; END IF;
  v_reference := 'CDWS-' || gen_random_uuid()::text;
  v_balance := v_balance - v_price;
  UPDATE public.wallets SET balance_kobo = v_balance, updated_at = now() WHERE customer_id = p_customer_id;
  INSERT INTO public.wallet_ledger(customer_id, tx_type, amount_kobo, balance_after_kobo, reference, description)
    VALUES(p_customer_id, 'debit', -v_price, v_balance, v_reference,
      'Meal subscription: ' || initcap(s.plan) || ' (' || initcap(s.tier) || ')');
  UPDATE public.subscriptions SET price_kobo = v_price WHERE id = s.id;
  PERFORM public.activate_subscription(s.id, v_reference);
  RETURN jsonb_build_object('reference', v_reference, 'balanceKobo', v_balance, 'already', false);
END; $function$;

CREATE OR REPLACE FUNCTION public.place_order (
  p_items           jsonb,
  p_payment_method  text,
  p_subscription_id uuid    DEFAULT NULL::uuid,
  p_loan_term_days  integer DEFAULT NULL::integer
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_cap bigint;
BEGIN
  PERFORM public.require_active_user();
  IF to_regprocedure('public.place_order_with_fulfillment(jsonb,text,text,text,bigint,uuid,integer,bigint)') IS NOT NULL THEN
    SELECT o.meal_cap_kobo INTO v_cap FROM public.outlets o JOIN public.profiles p ON p.outlet_id=o.id WHERE p.id=auth.uid();
    RETURN public.place_order_with_fulfillment(p_items,p_payment_method,'pickup',NULL,NULL,p_subscription_id,p_loan_term_days,v_cap);
  END IF;
  RETURN public.place_order_with_fulfillment(p_items,p_payment_method,'pickup',NULL,NULL,p_subscription_id,p_loan_term_days);
END; $function$;

CREATE OR REPLACE FUNCTION public.place_order_with_fulfillment (
  p_items                  jsonb,
  p_payment_method         text,
  p_fulfillment_method     text,
  p_delivery_address       text    DEFAULT NULL::text,
  p_expected_fee_kobo      bigint  DEFAULT NULL::bigint,
  p_subscription_id        uuid    DEFAULT NULL::uuid,
  p_loan_term_days         integer DEFAULT NULL::integer,
  p_expected_meal_cap_kobo bigint  DEFAULT NULL::bigint
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
 v_wallet_debit bigint:=0; v_wallet_description text; v_cap bigint; v_copay bigint:=0; v_covered bigint:=0; v_wallet_charge bigint; v_required text; v_customer uuid:=auth.uid(); v_outlet uuid; v_total bigint:=0; v_food bigint; v_fee bigint:=0; v_order_id uuid; v_ref text; item jsonb; mi record; v_ent record; v_balance bigint; v_avail bigint; v_locked bigint; v_loan_id uuid; v_charge_pct int; v_charge bigint; v_limit bigint; v_reg timestamptz; v_verified text; v_tokens bigint; v_qty int;
BEGIN PERFORM public.require_active_user();
 IF v_customer IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
 IF p_payment_method IS NULL OR p_payment_method NOT IN ('cash_wallet','tokens','subscription_entitlement','food_credit') THEN RAISE EXCEPTION 'Invalid payment method'; END IF;
 IF p_fulfillment_method IS NULL OR p_fulfillment_method NOT IN ('delivery','pickup') THEN RAISE EXCEPTION 'Choose delivery or pickup'; END IF;
 IF p_items IS NULL OR jsonb_typeof(p_items)<>'array' THEN RAISE EXCEPTION 'Order items required'; END IF;
 IF jsonb_array_length(p_items)=0 OR jsonb_array_length(p_items)>100 THEN RAISE EXCEPTION 'Invalid order size'; END IF;
 SELECT outlet_id,created_at,verification_status INTO v_outlet,v_reg,v_verified FROM public.profiles WHERE id=v_customer FOR UPDATE;
 IF v_outlet IS NULL THEN RAISE EXCEPTION 'No outlet assigned'; END IF;
 SELECT meal_cap_kobo INTO v_cap FROM public.outlets WHERE id=v_outlet FOR SHARE;
 IF p_fulfillment_method='delivery' THEN
  IF p_delivery_address IS NULL OR length(trim(p_delivery_address))<5 OR length(trim(p_delivery_address))>500 THEN RAISE EXCEPTION 'Enter your delivery address (5–500 characters)'; END IF;
  SELECT delivery_fee_kobo INTO v_fee FROM public.outlets WHERE id=v_outlet FOR SHARE;
  IF p_expected_fee_kobo IS NULL OR p_expected_fee_kobo<>v_fee THEN RAISE EXCEPTION 'The outlet delivery fee changed. Refresh and confirm the new fee'; END IF;
 END IF;
 FOR item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
  v_qty:=(item->>'quantity')::int;
  IF v_qty IS NULL OR v_qty<1 OR v_qty>100 THEN RAISE EXCEPTION 'Invalid quantity'; END IF;
  SELECT * INTO mi FROM public.menu_items WHERE id=(item->>'menu_item_id')::uuid AND outlet_id=v_outlet AND is_available=true FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Menu item not available at your outlet'; END IF;
  IF p_payment_method='food_credit' AND NOT mi.is_credit_eligible THEN RAISE EXCEPTION 'Item % is not eligible for Eat Now & Pay Later',mi.name; END IF;
  v_total:=v_total+mi.price_kobo*v_qty;
 END LOOP;
 IF v_total<=0 THEN RAISE EXCEPTION 'Order total must be positive'; END IF;
 v_food:=v_total; v_total:=v_total+v_fee; v_order_id:=gen_random_uuid();
 v_ref:='ORD-'||upper(left(replace(gen_random_uuid()::text,'-',''),10));
 IF p_payment_method='cash_wallet' THEN
  SELECT balance_kobo INTO v_balance FROM public.wallets WHERE customer_id=v_customer FOR UPDATE;
  IF v_balance IS NULL OR v_balance<v_total THEN RAISE EXCEPTION 'Insufficient wallet balance including delivery'; END IF;
  UPDATE public.wallets SET balance_kobo=balance_kobo-v_total,updated_at=now() WHERE customer_id=v_customer RETURNING balance_kobo INTO v_balance;
  v_wallet_debit:=v_total; v_wallet_description:='Food order including delivery fee';
 ELSIF p_payment_method='tokens' THEN
  v_tokens:=(v_total+99)/100;
  SELECT available_tokens,locked_tokens INTO v_avail,v_locked FROM public.token_accounts WHERE customer_id=v_customer FOR UPDATE;
  IF v_avail IS NULL OR v_avail<v_tokens THEN RAISE EXCEPTION 'Insufficient tokens including delivery: need %',v_tokens; END IF;
  UPDATE public.token_accounts SET available_tokens=available_tokens-v_tokens,updated_at=now() WHERE customer_id=v_customer RETURNING available_tokens,locked_tokens INTO v_avail,v_locked;
  INSERT INTO public.token_ledger(customer_id,tx_type,amount,to_available,available_after,locked_after,reference,description) VALUES(v_customer,'spend',v_tokens,-v_tokens,v_avail,v_locked,v_ref,'Food order including delivery paid with tokens');
 ELSIF p_payment_method='subscription_entitlement' THEN
  IF p_subscription_id IS NULL THEN RAISE EXCEPTION 'Subscription required'; END IF;
  PERFORM 1 FROM public.subscriptions WHERE id=p_subscription_id AND customer_id=v_customer AND outlet_id=v_outlet AND status='active' FOR SHARE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Active subscription at this outlet required'; END IF;
  SELECT * INTO v_ent FROM public.meal_entitlements WHERE subscription_id=p_subscription_id AND customer_id=v_customer AND service_date=(now() AT TIME ZONE 'Africa/Lagos')::date FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'No meal entitlement for today'; END IF;
  IF v_ent.redeemed>=v_ent.allowance THEN RAISE EXCEPTION 'No meals left today'; END IF;
  -- Older deployed clients omit this quote; always charge the authoritative cap.
  IF p_expected_meal_cap_kobo IS NOT NULL AND p_expected_meal_cap_kobo<>v_cap THEN RAISE EXCEPTION 'The outlet meal cap changed. Refresh and confirm the new co-pay'; END IF;
  v_covered:=least(v_food,v_cap);
  v_copay:=greatest(v_food-v_cap,0);
  v_wallet_charge:=v_copay+v_fee;
  IF v_wallet_charge>0 THEN
   SELECT balance_kobo INTO v_balance FROM public.wallets WHERE customer_id=v_customer FOR UPDATE;
   IF v_balance IS NULL OR v_balance<v_wallet_charge THEN
    v_required:=to_char(v_wallet_charge/100.0,'FM999,999,999,999,990.00');
    IF v_wallet_charge%100=0 THEN v_required:=split_part(v_required,'.',1); END IF;
    RAISE EXCEPTION 'Your cash wallet needs ₦% to cover the meal co-pay and delivery fee. Please top up your wallet to complete this order.',v_required;
   END IF;
   UPDATE public.wallets SET balance_kobo=balance_kobo-v_wallet_charge,updated_at=now() WHERE customer_id=v_customer RETURNING balance_kobo INTO v_balance;
   v_wallet_debit:=v_wallet_charge; v_wallet_description:='Subscription meal co-pay and delivery fee';
  END IF;
  UPDATE public.meal_entitlements SET redeemed=redeemed+1 WHERE id=v_ent.id;
  v_total:=v_wallet_charge;
 ELSE
  IF now()-v_reg<interval '24 hours' THEN RAISE EXCEPTION 'Eat Now & Pay Later unlocks 24 hours after registration'; END IF;
  IF v_verified<>'verified' THEN RAISE EXCEPTION 'Verify your phone number first'; END IF;
  IF p_loan_term_days IS NULL OR p_loan_term_days NOT IN (7,14,30) THEN RAISE EXCEPTION 'Invalid repayment term'; END IF;
  IF EXISTS(SELECT 1 FROM public.loans WHERE customer_id=v_customer AND status IN ('active','partially_repaid','overdue','under_dispute')) THEN RAISE EXCEPTION 'Repay your outstanding loan before borrowing again'; END IF;
  INSERT INTO public.customer_credit(customer_id) VALUES(v_customer) ON CONFLICT DO NOTHING;
  SELECT credit_limit_kobo-outstanding_kobo INTO v_limit FROM public.customer_credit WHERE customer_id=v_customer FOR UPDATE;
  IF v_total>v_limit THEN RAISE EXCEPTION 'Order including delivery exceeds your available credit'; END IF;
  SELECT CASE p_loan_term_days WHEN 7 THEN loan_rate_7d_pct WHEN 14 THEN loan_rate_14d_pct ELSE loan_rate_30d_pct END INTO v_charge_pct FROM public.outlets WHERE id=v_outlet FOR SHARE;
  v_charge:=(v_total*v_charge_pct+99)/100;
  INSERT INTO public.loans(customer_id,outlet_id,principal_kobo,charge_kobo,total_due_kobo,term_days,due_at,status,item_summary) VALUES(v_customer,v_outlet,v_total,v_charge,v_total+v_charge,p_loan_term_days,now()+make_interval(days=>p_loan_term_days),'active',left((SELECT string_agg(m2.name||' x'||(it->>'quantity'),', ') FROM jsonb_array_elements(p_items) it JOIN public.menu_items m2 ON m2.id=(it->>'menu_item_id')::uuid),300)) RETURNING id INTO v_loan_id;
  UPDATE public.customer_credit SET outstanding_kobo=outstanding_kobo+v_total+v_charge,updated_at=now() WHERE customer_id=v_customer;
 END IF;
 INSERT INTO public.orders(id,customer_id,outlet_id,payment_method,total_kobo,tokens_used,subscription_id,loan_id,status,reference,fulfillment_method,delivery_fee_kobo,delivery_address,meal_cap_kobo,meal_plan_covered_kobo,meal_copay_kobo) VALUES(v_order_id,v_customer,v_outlet,p_payment_method,v_total,v_tokens,CASE WHEN p_payment_method='subscription_entitlement' THEN p_subscription_id ELSE NULL END,v_loan_id,'confirmed',v_ref,p_fulfillment_method,v_fee,CASE WHEN p_fulfillment_method='delivery' THEN trim(p_delivery_address) ELSE NULL END,CASE WHEN p_payment_method='subscription_entitlement' THEN v_cap ELSE NULL END,v_covered,v_copay);
 IF v_wallet_debit>0 THEN
  INSERT INTO public.wallet_ledger(customer_id,tx_type,amount_kobo,balance_after_kobo,reference,related_order_id,description)
  VALUES(v_customer,'debit',-v_wallet_debit,v_balance,v_ref,v_order_id,v_wallet_description);
 END IF;
 FOR item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
  SELECT name,price_kobo INTO mi FROM public.menu_items WHERE id=(item->>'menu_item_id')::uuid;
  INSERT INTO public.order_items(order_id,menu_item_id,item_name,unit_price_kobo,quantity) VALUES(v_order_id,(item->>'menu_item_id')::uuid,mi.name,mi.price_kobo,(item->>'quantity')::int);
 END LOOP;
 PERFORM public.unlock_referral_reward(v_customer);
 INSERT INTO public.notifications(customer_id,title,body) VALUES(v_customer,'Order placed','Order '||v_ref||' confirmed for '||p_fulfillment_method||'.');
 RETURN jsonb_build_object('order_id',v_order_id,'reference',v_ref,'total_kobo',v_total,'delivery_fee_kobo',v_fee,'loan_id',v_loan_id,'food_kobo',v_food,'meal_cap_kobo',v_cap,'meal_plan_covered_kobo',v_covered,'meal_copay_kobo',v_copay);
END; $function$;

CREATE OR REPLACE FUNCTION public.place_order_with_rate_quote (
  p_items                  jsonb,
  p_payment_method         text,
  p_fulfillment_method     text,
  p_delivery_address       text    DEFAULT NULL::text,
  p_expected_fee_kobo      bigint  DEFAULT NULL::bigint,
  p_subscription_id        uuid    DEFAULT NULL::uuid,
  p_loan_term_days         integer DEFAULT NULL::integer,
  p_expected_meal_cap_kobo bigint  DEFAULT NULL::bigint,
  p_expected_loan_rate_pct integer DEFAULT NULL::integer
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_outlet uuid; v_rate integer; v_result jsonb; v_loan public.loans%ROWTYPE;
BEGIN
 PERFORM public.require_active_user();
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
 -- Same lock order as checkout: profile, then outlet. Rate remains fixed until commit.
 SELECT outlet_id INTO v_outlet FROM public.profiles WHERE id=auth.uid() FOR UPDATE;
 IF p_payment_method='food_credit' THEN
  IF p_loan_term_days IS NULL OR p_loan_term_days NOT IN (7,14,30) THEN RAISE EXCEPTION 'Invalid repayment term'; END IF;
  SELECT CASE p_loan_term_days WHEN 7 THEN loan_rate_7d_pct WHEN 14 THEN loan_rate_14d_pct ELSE loan_rate_30d_pct END INTO v_rate FROM public.outlets WHERE id=v_outlet FOR SHARE;
  IF v_rate IS NULL OR p_expected_loan_rate_pct IS NULL OR p_expected_loan_rate_pct<>v_rate THEN RAISE EXCEPTION 'Your outlet Pay Later rate changed. Review the updated rate and confirm again.'; END IF;
 END IF;
 v_result:=public.place_order_with_fulfillment(p_items,p_payment_method,p_fulfillment_method,p_delivery_address,p_expected_fee_kobo,p_subscription_id,p_loan_term_days,p_expected_meal_cap_kobo);
 IF p_payment_method='food_credit' THEN
  SELECT * INTO v_loan FROM public.loans WHERE id=(v_result->>'loan_id')::uuid;
  v_result:=v_result||jsonb_build_object('loan_rate_pct',v_rate,'loan_charge_kobo',v_loan.charge_kobo,'loan_total_due_kobo',v_loan.total_due_kobo);
 END IF;
 RETURN v_result;
END; $function$;

REVOKE ALL ON FUNCTION "public"."place_order_with_rate_quote"(jsonb, text, text, text, bigint, uuid, integer, bigint, integer) FROM PUBLIC, "anon";

CREATE OR REPLACE FUNCTION public.prepare_card_order (
  p_customer_id uuid,
  p_items       jsonb,
  p_reference   text
)
  RETURNS uuid
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_outlet uuid; v_order uuid; v_total bigint := 0; item jsonb; mi record; v_qty integer;
BEGIN
 SELECT outlet_id INTO v_outlet FROM public.profiles WHERE id=p_customer_id AND is_active=true FOR SHARE;
 IF v_outlet IS NULL THEN RAISE EXCEPTION 'No active outlet assignment'; END IF;
 IF jsonb_typeof(p_items) <> 'array' OR jsonb_array_length(p_items) NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'Invalid order'; END IF;
 INSERT INTO public.orders(customer_id,outlet_id,payment_method,total_kobo,status,reference) VALUES(p_customer_id,v_outlet,'card',0,'pending',p_reference) RETURNING id INTO v_order;
 FOR item IN SELECT * FROM jsonb_array_elements(p_items) LOOP
  v_qty := (item->>'quantity')::integer;
  IF v_qty IS NULL OR v_qty NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'Invalid quantity'; END IF;
  SELECT * INTO mi FROM public.menu_items WHERE id=(item->>'menu_item_id')::uuid AND outlet_id=v_outlet AND is_available=true FOR SHARE;
  IF NOT FOUND OR mi.price_kobo <= 0 THEN RAISE EXCEPTION 'Menu item not available at your outlet'; END IF;
  v_total := v_total + mi.price_kobo*v_qty;
  INSERT INTO public.order_items(order_id,menu_item_id,item_name,unit_price_kobo,quantity) VALUES(v_order,mi.id,mi.name,mi.price_kobo,v_qty);
 END LOOP;
 IF v_total <= 0 OR v_total > 9007199254740991 THEN RAISE EXCEPTION 'Invalid order total'; END IF;
 UPDATE public.orders SET total_kobo=v_total WHERE id=v_order;
 INSERT INTO public.payment_transactions(customer_id,purpose,amount_kobo,paystack_reference,status,related_id) VALUES(p_customer_id,'order_payment',v_total,p_reference,'pending',v_order);
 RETURN v_order;
END; $function$;

CREATE OR REPLACE FUNCTION public.prepare_gift_payment (
  p_reference text,
  p_input     jsonb
)
  RETURNS bigint
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE p record; o record; mi record; v_price bigint; v_fee bigint := 0; v_selection jsonb := '{}';
BEGIN
  SELECT * INTO p FROM public.profiles WHERE customer_code = p_input->>'foodieId' AND is_active FOR SHARE;
  IF NOT FOUND OR NOT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = p.id AND role = 'customer') THEN
    RAISE EXCEPTION 'Recipient not available';
  END IF;
  SELECT * INTO o FROM public.outlets WHERE id = p.outlet_id AND status = 'active' FOR SHARE;
  IF NOT FOUND OR o.id IS DISTINCT FROM (p_input->>'outletId')::uuid THEN RAISE EXCEPTION 'Recipient outlet changed. Verify the Foodie ID again'; END IF;
  IF p_input->>'kind' = 'wallet' THEN
    v_price := (p_input->>'expectedAmountKobo')::bigint;
  ELSIF p_input->>'kind' = 'plan' THEN
    SELECT price_kobo INTO v_price FROM public.outlet_plan_prices
      WHERE outlet_id = o.id AND plan = p_input->>'plan' AND tier = p_input->>'tier' AND is_active FOR SHARE;
    IF NOT FOUND OR v_price <= 0 THEN RAISE EXCEPTION 'Plan is unavailable'; END IF;
    v_selection := jsonb_build_object('plan',p_input->>'plan','tier',p_input->>'tier');
  ELSIF p_input->>'kind' = 'meal' THEN
    SELECT * INTO mi FROM public.menu_items WHERE id = (p_input->>'menuItemId')::uuid AND outlet_id = o.id AND is_available FOR SHARE;
    IF NOT FOUND OR mi.price_kobo <= 0 THEN RAISE EXCEPTION 'Meal is unavailable'; END IF;
    IF p_input->>'fulfillment' IS NULL OR p_input->>'fulfillment' NOT IN ('pickup','delivery') THEN RAISE EXCEPTION 'Choose delivery or pickup'; END IF;
    IF p_input->>'fulfillment' = 'delivery' THEN
      IF length(trim(coalesce(p_input->>'address',''))) NOT BETWEEN 5 AND 500 THEN RAISE EXCEPTION 'Enter a campus delivery address'; END IF;
      v_fee := o.delivery_fee_kobo;
    END IF;
    v_price := mi.price_kobo + v_fee;
    v_selection := jsonb_build_object('menuItemId',mi.id,'name',mi.name,'foodKobo',mi.price_kobo,
      'fulfillment',p_input->>'fulfillment','deliveryFeeKobo',v_fee,
      'address',CASE WHEN p_input->>'fulfillment' = 'delivery' THEN trim(p_input->>'address') ELSE NULL END);
  ELSE RAISE EXCEPTION 'Choose a gift'; END IF;
  IF v_price IS NULL OR v_price IS DISTINCT FROM (p_input->>'expectedAmountKobo')::bigint THEN RAISE EXCEPTION 'Price changed. Verify the recipient again to refresh prices'; END IF;
  INSERT INTO public.gift_payments(reference,customer_id,outlet_id,kind,amount_kobo,sponsor_name,sponsor_email,note,selection)
    VALUES(p_reference,p.id,o.id,p_input->>'kind',v_price,trim(p_input->>'sponsorName'),trim(p_input->>'sponsorEmail'),coalesce(p_input->>'note',''),v_selection);
  RETURN v_price;
END; $function$;

CREATE OR REPLACE FUNCTION public.prepare_subscription_payment (
  p_customer_id     uuid,
  p_subscription_id uuid,
  p_reference       text
)
  RETURNS bigint
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE s record; v_outlet uuid; v_price bigint;
BEGIN
  SELECT outlet_id INTO v_outlet FROM public.profiles WHERE id = p_customer_id AND is_active FOR SHARE;
  IF NOT FOUND OR v_outlet IS NULL THEN RAISE EXCEPTION 'An active account with an assigned outlet is required'; END IF;
  SELECT * INTO s FROM public.subscriptions WHERE id = p_subscription_id AND customer_id = p_customer_id FOR UPDATE;
  IF NOT FOUND OR s.outlet_id IS DISTINCT FROM v_outlet OR s.status NOT IN ('awaiting_payment', 'renewal_pending') THEN
    RAISE EXCEPTION 'Subscription is not awaiting payment at your outlet';
  END IF;
  SELECT price_kobo INTO v_price FROM public.outlet_plan_prices
    WHERE outlet_id = v_outlet AND plan = s.plan AND tier = s.tier AND is_active FOR SHARE;
  IF NOT FOUND OR v_price <= 0 THEN RAISE EXCEPTION 'This plan is not available at your outlet'; END IF;
  UPDATE public.subscriptions SET price_kobo = v_price WHERE id = s.id;
  INSERT INTO public.payment_transactions(customer_id, purpose, amount_kobo, paystack_reference, status, related_id, checkout_snapshot)
    VALUES(p_customer_id, 'subscription', v_price, p_reference, 'pending', s.id,
      jsonb_build_object('customer_id',p_customer_id,'outlet_id',v_outlet,'plan',s.plan,'tier',s.tier,'price_kobo',v_price));
  RETURN v_price;
END; $function$;

CREATE OR REPLACE FUNCTION public.prevent_locked_outlet_manager_menu_price_edit()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_outlet_id uuid;
  v_locked boolean;
  v_old_locked boolean := false;
BEGIN
  v_outlet_id := CASE WHEN TG_OP = 'DELETE' THEN OLD.outlet_id ELSE NEW.outlet_id END;
  SELECT price_edit_locked INTO v_locked
  FROM public.outlets
  WHERE id = v_outlet_id;

  IF TG_OP = 'UPDATE' THEN
    SELECT price_edit_locked INTO v_old_locked
    FROM public.outlets
    WHERE id = OLD.outlet_id;
  END IF;

  IF (COALESCE(v_locked, false) OR v_old_locked)
    AND (public.is_outlet_manager(v_outlet_id) OR (TG_OP = 'UPDATE' AND public.is_outlet_manager(OLD.outlet_id)))
    AND NOT public.is_central_admin() THEN
    IF TG_OP IN ('INSERT', 'DELETE') THEN
      RAISE EXCEPTION 'Headquarters has locked price edits for this outlet';
    END IF;
    IF NEW.price_kobo IS DISTINCT FROM OLD.price_kobo THEN
      RAISE EXCEPTION 'Headquarters has locked price edits for this outlet';
    END IF;
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.process_overdue_loans()
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE r record; v_loans integer := 0; v_customers uuid[] := '{}'; c uuid;
BEGIN
  FOR r IN SELECT id, customer_id FROM public.loans
    WHERE status IN ('active', 'partially_repaid', 'overdue') AND due_at < now() ORDER BY due_at LOOP
    PERFORM public.accrue_loan_overdue(r.id);
    v_loans := v_loans + 1;
    IF NOT (r.customer_id = ANY (v_customers)) THEN v_customers := v_customers || r.customer_id; END IF;
  END LOOP;
  FOREACH c IN ARRAY v_customers LOOP PERFORM public.refresh_customer_outstanding(c); END LOOP;
  RETURN jsonb_build_object('loans', v_loans, 'customers', coalesce(array_length(v_customers, 1), 0));
END; $function$;

CREATE OR REPLACE FUNCTION public.refresh_customer_outstanding (
  p_customer uuid
)
  RETURNS bigint
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_total bigint;
BEGIN
  SELECT coalesce(sum(public.loan_outstanding_kobo(l.id)), 0)::bigint INTO v_total
    FROM public.loans l WHERE l.customer_id = p_customer AND l.status IN ('active', 'partially_repaid', 'overdue');
  UPDATE public.customer_credit SET outstanding_kobo = v_total, updated_at = now() WHERE customer_id = p_customer;
  RETURN v_total;
END; $function$;

CREATE OR REPLACE FUNCTION public.refund_subscription_delivery()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN
 IF OLD.status='confirmed' AND NEW.status='cancelled' AND OLD.payment_method='subscription_entitlement' AND OLD.total_kobo>0 THEN
  PERFORM public.apply_wallet_refund(OLD.customer_id,OLD.total_kobo,'DELIVERY-REFUND-'||OLD.id::text,OLD.id);
 END IF;
 RETURN NEW;
END; $function$;

CREATE OR REPLACE FUNCTION public.remove_pending_subscription (
  p_customer_id     uuid,
  p_subscription_id uuid
)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE s record;
BEGIN
  SELECT * INTO s FROM public.subscriptions WHERE id = p_subscription_id AND customer_id = p_customer_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Subscription not found for your account'; END IF;
  IF s.status = 'cancelled' AND s.payment_reference IS NULL THEN RETURN; END IF;
  IF s.status <> 'awaiting_payment' OR s.payment_reference IS NOT NULL THEN RAISE EXCEPTION 'Only an unpaid plan can be removed'; END IF;
  UPDATE public.subscriptions SET status = 'cancelled' WHERE id = s.id;
END; $function$;

CREATE OR REPLACE FUNCTION public.repay_loan (
  p_loan_id     uuid,
  p_amount_kobo bigint
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_customer uuid := auth.uid();
BEGIN PERFORM public.require_active_user();
  IF v_customer IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  RETURN public.apply_loan_repayment(v_customer, p_loan_id, p_amount_kobo,
    'REP-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10)), 'Loan repayment');
END; $function$;

CREATE OR REPLACE FUNCTION public.request_otp (
  p_purpose text DEFAULT 'food_credit'::text
)
  RETURNS text
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
declare
  v_customer uuid := auth.uid();
  v_code text;
begin
  if v_customer is null then raise exception 'Not authenticated'; end if;
  if exists (select 1 from public.otp_codes where customer_id = v_customer and created_at > now() - interval '60 seconds') then
    raise exception 'Please wait before requesting another code';
  end if;
  v_code := lpad((floor(random() * 100000))::int::text, 5, '0');
  insert into public.otp_codes (customer_id, code_hash, purpose, expires_at)
    values (v_customer, encode(sha256(convert_to(v_code || ':' || v_customer::text, 'utf8')), 'hex'), p_purpose, now() + interval '5 minutes');
  return v_code; -- demo: SMS delivery not yet configured; replace with SMS gateway call
end;
$function$;

CREATE OR REPLACE FUNCTION public.require_active_user()
  RETURNS void
  LANGUAGE plpgsql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_user() THEN
    RAISE EXCEPTION 'Account is frozen or unavailable' USING ERRCODE='42501';
  END IF;
END; $function$;

CREATE OR REPLACE FUNCTION public.require_transferable_tokens_for_transfer()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE
  v_transferable bigint;
BEGIN
  IF TG_OP = 'INSERT' AND NEW.status = 'success' THEN
    SELECT transferable_tokens INTO v_transferable
    FROM public.token_accounts
    WHERE customer_id = NEW.sender_id
    FOR SHARE;
  ELSIF TG_OP = 'UPDATE' AND NEW.status = 'success' AND OLD.status IS DISTINCT FROM 'success' THEN
    SELECT transferable_tokens INTO v_transferable
    FROM public.token_accounts
    WHERE customer_id = NEW.sender_id
    FOR SHARE;
  ELSE
    RETURN NEW;
  END IF;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Token account not found';
  END IF;
  IF v_transferable < NEW.principal_tokens + NEW.fee_tokens THEN
    RAISE EXCEPTION 'Welcome tokens cannot be transferred; use earned or purchased tokens';
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.reset_phone_verification()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SET search_path TO 'public'
  AS $function$
BEGIN
  IF NEW.phone IS DISTINCT FROM OLD.phone THEN NEW.verification_status := 'unverified'; END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.set_outlet_delivery_fee (
  p_outlet_id uuid,
  p_fee_kobo  bigint
)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN PERFORM public.require_active_user();
 IF auth.uid() IS NULL OR NOT (public.is_outlet_manager(p_outlet_id) OR public.is_central_admin()) THEN RAISE EXCEPTION 'Only this outlet manager or headquarters can adjust delivery fees'; END IF;
 IF p_fee_kobo IS NULL OR p_fee_kobo < 0 OR p_fee_kobo > 9007199254740991 THEN RAISE EXCEPTION 'Enter a valid non-negative delivery fee'; END IF;
 UPDATE public.outlets SET delivery_fee_kobo=p_fee_kobo WHERE id=p_outlet_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'Outlet not found'; END IF;
 INSERT INTO public.audit_logs(actor_id,action,entity,entity_id,details) VALUES(auth.uid(),'set_delivery_fee','outlets',p_outlet_id::text,jsonb_build_object('delivery_fee_kobo',p_fee_kobo));
END; $function$;

CREATE OR REPLACE FUNCTION public.settle_verified_gift (
  p_reference   text,
  p_amount_kobo bigint,
  p_currency    text,
  p_payload     jsonb
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE g record; v_related uuid; v_fallback boolean := false; v_start date; v_end date; v_today date := (now() AT TIME ZONE 'Africa/Lagos')::date;
BEGIN
  SELECT * INTO g FROM public.gift_payments WHERE reference = p_reference FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('applied',false,'status','unknown_reference'); END IF;
  IF p_currency IS DISTINCT FROM 'NGN' OR p_amount_kobo IS DISTINCT FROM g.amount_kobo
    OR p_payload->>'status' IS DISTINCT FROM 'success' OR p_payload->>'reference' IS DISTINCT FROM p_reference THEN
    RETURN jsonb_build_object('applied',false,'status','verification_mismatch');
  END IF;
  IF g.status = 'success' THEN RETURN jsonb_build_object('applied',true,'status','success','already',true,'kind',g.kind,'walletFallback',g.wallet_fallback); END IF;
  PERFORM 1 FROM public.profiles WHERE id = g.customer_id AND is_active AND outlet_id = g.outlet_id FOR SHARE;
  v_fallback := NOT FOUND;
  PERFORM 1 FROM public.outlets WHERE id = g.outlet_id AND status = 'active' FOR SHARE;
  v_fallback := v_fallback OR NOT FOUND;
  IF g.kind = 'meal' AND NOT v_fallback THEN
    PERFORM 1 FROM public.menu_items WHERE id = (g.selection->>'menuItemId')::uuid AND outlet_id = g.outlet_id AND is_available FOR SHARE;
    v_fallback := NOT FOUND;
  END IF;
  IF g.kind = 'wallet' OR v_fallback THEN
    PERFORM public.apply_wallet_funding(g.customer_id,g.amount_kobo,p_reference);
  ELSIF g.kind = 'plan' THEN
    IF g.selection->>'plan' = 'weekend' THEN
      v_start := v_today + ((5 - extract(dow FROM v_today)::int + 7) % 7);
      v_end := v_start + 2;
    ELSIF g.selection->>'plan' = 'weekly' THEN v_start := v_today; v_end := v_start + 6;
    ELSE v_start := v_today; v_end := (date_trunc('month',v_today) + interval '1 month - 1 day')::date;
    END IF;
    INSERT INTO public.subscriptions(customer_id,outlet_id,plan,tier,price_kobo,status,start_date,end_date,payment_reference,activated_at)
      VALUES(g.customer_id,g.outlet_id,g.selection->>'plan',g.selection->>'tier',g.amount_kobo,'active',v_start,v_end,p_reference,now()) RETURNING id INTO v_related;
    INSERT INTO public.meal_entitlements(subscription_id,customer_id,service_date,allowance)
      SELECT v_related,g.customer_id,d::date,CASE g.selection->>'tier' WHEN 'basic' THEN 1 WHEN 'standard' THEN 2 ELSE 3 END
      FROM generate_series(v_start::timestamp,v_end::timestamp,interval '1 day') d;
  ELSE
    BEGIN
      INSERT INTO public.orders(customer_id,outlet_id,payment_method,total_kobo,status,reference,fulfillment_method,delivery_fee_kobo,delivery_address)
        VALUES(g.customer_id,g.outlet_id,'card',g.amount_kobo,'confirmed',p_reference,g.selection->>'fulfillment',
          (g.selection->>'deliveryFeeKobo')::bigint,g.selection->>'address') RETURNING id INTO v_related;
      INSERT INTO public.order_items(order_id,menu_item_id,item_name,unit_price_kobo,quantity)
        VALUES(v_related,(g.selection->>'menuItemId')::uuid,g.selection->>'name',(g.selection->>'foodKobo')::bigint,1);
      PERFORM public.unlock_referral_reward(g.customer_id);
    EXCEPTION WHEN raise_exception THEN
      v_fallback := true; v_related := NULL;
      PERFORM public.apply_wallet_funding(g.customer_id,g.amount_kobo,p_reference);
    END;
  END IF;
  INSERT INTO public.notifications(customer_id,title,body) VALUES(g.customer_id,'A gift from ' || g.sponsor_name,
    CASE WHEN v_fallback THEN 'Your gift payment was credited to your wallet.' WHEN g.kind = 'wallet' THEN 'Your wallet was funded.'
      WHEN g.kind = 'plan' THEN 'Your meal plan is active.' ELSE 'A Surprise Gift meal is with your campus kitchen.' END
    || CASE WHEN g.note <> '' THEN ' Message: ' || g.note ELSE '' END);
  UPDATE public.gift_payments SET status = 'success',verified_at = now(),payload = p_payload,related_id = v_related,wallet_fallback = v_fallback WHERE reference = p_reference;
  RETURN jsonb_build_object('applied',true,'status','success','already',false,'kind',g.kind,'walletFallback',v_fallback);
END; $function$;

CREATE OR REPLACE FUNCTION public.settle_verified_payment (
  p_reference   text,
  p_amount_kobo bigint,
  p_currency    text,
  p_payload     jsonb
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE tx record; o record; s record; v_wallet_credit boolean := false;
BEGIN
  SELECT * INTO tx FROM public.payment_transactions WHERE paystack_reference = p_reference FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('applied',false,'status','unknown_reference','purpose',null); END IF;
  IF p_currency IS DISTINCT FROM 'NGN' OR p_amount_kobo IS DISTINCT FROM tx.amount_kobo OR p_payload->>'status' IS DISTINCT FROM 'success' OR p_payload->>'reference' IS DISTINCT FROM p_reference THEN
    RETURN jsonb_build_object('applied',false,'status','verification_mismatch','purpose',tx.purpose);
  END IF;
  IF tx.status = 'success' THEN
    RETURN jsonb_build_object('applied',true,'status','success','purpose',tx.purpose,'already',true,
      'creditedToWallet',tx.purpose = 'subscription' AND EXISTS(SELECT 1 FROM public.wallet_ledger WHERE customer_id = tx.customer_id AND reference = p_reference AND tx_type = 'funding'));
  END IF;
  IF tx.purpose = 'wallet_funding' THEN
    PERFORM public.apply_wallet_funding(tx.customer_id,tx.amount_kobo,p_reference);
  ELSIF tx.purpose = 'subscription' THEN
    SELECT * INTO s FROM public.subscriptions WHERE id = tx.related_id AND customer_id = tx.customer_id FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Subscription does not match payment'; END IF;
    IF s.payment_reference = p_reference THEN
      NULL; -- This reference already activated the plan; never credit it again.
    ELSIF s.status IN ('awaiting_payment','renewal_pending') AND s.price_kobo = tx.amount_kobo
      AND EXISTS(SELECT 1 FROM public.profiles p JOIN public.outlets quoted_outlet ON quoted_outlet.id=p.outlet_id
        WHERE p.id=s.customer_id AND p.is_active AND p.outlet_id=s.outlet_id AND quoted_outlet.status='active')
      AND (tx.checkout_snapshot = jsonb_build_object('customer_id',s.customer_id,'outlet_id',s.outlet_id,'plan',s.plan,'tier',s.tier,'price_kobo',s.price_kobo)
        OR (tx.checkout_snapshot IS NULL AND EXISTS(SELECT 1 FROM public.outlet_plan_prices price
          WHERE price.outlet_id=s.outlet_id AND price.plan=s.plan AND price.tier=s.tier AND price.is_active AND price.price_kobo=tx.amount_kobo))) THEN
      PERFORM public.activate_subscription(s.id,p_reference);
    ELSE
      PERFORM public.apply_wallet_funding(tx.customer_id,tx.amount_kobo,p_reference);
      v_wallet_credit := true;
    END IF;
  ELSIF tx.purpose = 'order_payment' THEN
    SELECT * INTO o FROM public.orders WHERE id=tx.related_id AND customer_id=tx.customer_id AND payment_method='card' AND total_kobo=tx.amount_kobo AND reference=p_reference FOR UPDATE;
    IF NOT FOUND OR o.status <> 'pending' THEN RAISE EXCEPTION 'Order cannot be confirmed'; END IF;
    UPDATE public.orders SET status='confirmed' WHERE id=o.id;
    PERFORM public.unlock_referral_reward(tx.customer_id);
    INSERT INTO public.notifications(customer_id,title,body) VALUES(tx.customer_id,'Order placed','Order '||o.reference||' confirmed at your outlet.');
  ELSE RAISE EXCEPTION 'Unsupported payment purpose'; END IF;
  UPDATE public.payment_transactions SET status='success',verified_at=now(),payload=p_payload WHERE id=tx.id;
  RETURN jsonb_build_object('applied',true,'status','success','purpose',tx.purpose,'creditedToWallet',v_wallet_credit);
END; $function$;

CREATE OR REPLACE FUNCTION public.sync_transferable_tokens_on_balance_change()
  RETURNS TRIGGER
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
BEGIN
  IF NEW.available_tokens < OLD.available_tokens
     AND NEW.transferable_tokens = OLD.transferable_tokens THEN
    NEW.transferable_tokens := GREATEST(
      0,
      OLD.transferable_tokens - (OLD.available_tokens - NEW.available_tokens)
    );
  END IF;
  NEW.transferable_tokens := LEAST(GREATEST(NEW.transferable_tokens, 0), NEW.available_tokens);
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.transfer_tokens (
  p_recipient_identifier text,
  p_principal            bigint,
  p_reference            text   DEFAULT NULL::text
)
  RETURNS jsonb
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
declare
  v_sender uuid := auth.uid();
  v_sender_outlet uuid;
  v_recipient public.profiles%rowtype;
  v_rec_avail bigint;
  v_rec_locked bigint;
  v_available bigint;
  v_locked bigint;
  v_fee bigint;
  v_sent_today bigint;
  v_ref text;
BEGIN PERFORM public.require_active_user(); PERFORM pg_advisory_xact_lock(hashtextextended(auth.uid()::text,740319));
  if v_sender is null then raise exception 'Not authenticated'; end if;
  if p_principal is null or p_principal <= 0 then raise exception 'Invalid transfer amount'; end if;

  select outlet_id into v_sender_outlet from public.profiles where id = v_sender;
  select * into v_recipient from public.profiles
    where upper(customer_code) = upper(btrim(p_recipient_identifier))
       or lower(email) = lower(btrim(p_recipient_identifier))
    limit 1;
  if not found then raise exception 'Recipient not found. Check the customer ID or email.'; end if;
  if v_recipient.id = v_sender then raise exception 'You cannot transfer tokens to yourself'; end if;
  if v_recipient.outlet_id is distinct from v_sender_outlet then
    raise exception 'Cross-outlet transfers are not allowed';
  end if;

  select coalesce((value->>'fee')::bigint, 10) into v_fee from public.system_config where key = 'token_transfer';

  select coalesce(sum(principal_tokens), 0) into v_sent_today from public.token_transfers
    where sender_id = v_sender and status = 'success'
      and (created_at at time zone 'Africa/Lagos')::date = (now() at time zone 'Africa/Lagos')::date;
  if v_sent_today + p_principal > 500 then
    raise exception 'Daily limit exceeded: you can transfer at most % more token(s) today', greatest(500 - v_sent_today, 0);
  end if;

  select available_tokens, locked_tokens into v_available, v_locked
    from public.token_accounts where customer_id = v_sender for update;
  if v_available < p_principal + v_fee then
    raise exception 'Insufficient available tokens: need % (principal + fee), have %', p_principal + v_fee, v_available;
  end if;

  v_ref := coalesce(p_reference, 'TRF-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10)));

  insert into public.token_transfers (sender_id, recipient_id, principal_tokens, fee_tokens, status, reference)
    values (v_sender, v_recipient.id, p_principal, v_fee, 'success', v_ref)
    returning id into v_ref;

  update public.token_accounts
    set available_tokens = available_tokens - (p_principal + v_fee), updated_at = now()
    where customer_id = v_sender
    returning available_tokens, locked_tokens into v_available, v_locked;

  insert into public.token_ledger (customer_id, tx_type, amount, to_available, available_after, locked_after, reference, related_transfer_id, related_customer_id, description) values
    (v_sender, 'transfer_out', p_principal, -(p_principal), v_available, v_locked, v_ref, null, v_recipient.id, 'Token transfer sent: ' || p_principal || ' tokens'),
    (v_sender, 'transfer_fee', v_fee, -(v_fee), v_available, v_locked, v_ref, null, null, 'Transfer fee: ' || v_fee || ' tokens');

  update public.token_accounts
    set available_tokens = available_tokens + p_principal, updated_at = now()
    where customer_id = v_recipient.id
    returning available_tokens, locked_tokens into v_rec_avail, v_rec_locked;

  insert into public.token_ledger (customer_id, tx_type, amount, to_available, available_after, locked_after, reference, related_transfer_id, related_customer_id, description) values
    (v_recipient.id, 'transfer_in', p_principal, p_principal, v_rec_avail, v_rec_locked, v_ref, null, v_sender, 'Token transfer received: ' || p_principal || ' tokens');

  insert into public.notifications (customer_id, title, body) values
    (v_sender, 'Tokens sent', 'You sent ' || p_principal || ' tokens (fee ' || v_fee || '). Ref ' || v_ref),
    (v_recipient.id, 'Tokens received', 'You received ' || p_principal || ' tokens. Ref ' || v_ref);

  return jsonb_build_object('reference', v_ref, 'principal', p_principal, 'fee', v_fee, 'recipient', v_recipient.full_name);
end;
$function$;

CREATE OR REPLACE FUNCTION public.unlock_referral_reward (
  p_referred_id uuid
)
  RETURNS void
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
declare
  r record;
  v_avail bigint; v_locked bigint;
begin
  select * into r from public.referrals
    where referred_id = p_referred_id and status = 'locked'
    for update;
  if not found then return; end if; -- idempotent
  update public.referrals set status = 'rewarded', rewarded_at = now() where id = r.id;
  select available_tokens, locked_tokens into v_avail, v_locked
    from public.token_accounts where customer_id = r.referrer_id for update;
  update public.token_accounts
    set available_tokens = available_tokens + r.locked_tokens, locked_tokens = locked_tokens - r.locked_tokens, updated_at = now()
    where customer_id = r.referrer_id;
  insert into public.token_ledger (customer_id, tx_type, amount, to_available, to_locked, available_after, locked_after, reference, related_customer_id, description)
    values (r.referrer_id, 'referral_unlock', r.locked_tokens, r.locked_tokens, -(r.locked_tokens), v_avail + r.locked_tokens, v_locked - r.locked_tokens,
      'REFU-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10)), p_referred_id,
      'Referral reward unlocked: ' || r.locked_tokens || ' tokens');
  insert into public.notifications (customer_id, title, body)
    values (r.referrer_id, 'Referral reward unlocked', 'Your ' || r.locked_tokens || ' referral tokens are now available.');
end;
$function$;

CREATE OR REPLACE FUNCTION public.verify_otp (
  p_code text
)
  RETURNS boolean
  LANGUAGE plpgsql
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
DECLARE v_customer uuid := auth.uid(); o record; v_phone text;
BEGIN
  IF v_customer IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  SELECT phone INTO v_phone FROM public.profiles WHERE id = v_customer AND is_active = true FOR UPDATE;
  IF NOT FOUND THEN RETURN false; END IF;
  SELECT * INTO o FROM public.otp_codes WHERE customer_id = v_customer AND consumed = false AND purpose = 'food_credit' ORDER BY created_at DESC LIMIT 1 FOR UPDATE;
  IF NOT FOUND THEN RETURN false; END IF;
  IF o.failed_attempts >= 5 OR o.expires_at <= now() OR o.phone IS DISTINCT FROM v_phone THEN RETURN false; END IF;
  IF btrim(p_code) !~ '^[0-9]{5}$' OR encode(sha256(convert_to(btrim(p_code) || ':' || v_customer::text, 'utf8')), 'hex') <> o.code_hash THEN
    UPDATE public.otp_codes SET failed_attempts = failed_attempts + 1 WHERE id = o.id;
    RETURN false;
  END IF;
  UPDATE public.otp_codes SET consumed = true WHERE id = o.id;
  UPDATE public.profiles SET verification_status = 'verified' WHERE id = v_customer;
  RETURN true;
END;
$function$;

CREATE OR REPLACE FUNCTION public.weekly_leaderboard()
  RETURNS TABLE (
    rank         bigint,
    display_name text,
    orders       bigint,
    checkins     bigint,
    points       bigint,
    is_me        boolean
  )
  LANGUAGE sql
  STABLE
  SECURITY DEFINER
  SET search_path TO 'public'
  AS $function$
  with me as (select id, outlet_id from public.profiles where id = auth.uid()),
  wk as (select date_trunc('week', now() at time zone 'Africa/Lagos')::date as start),
  players as (
    select p.id, p.full_name from public.profiles p, me
    where p.outlet_id = me.outlet_id and me.outlet_id is not null
      and (p.leaderboard_opt_in or p.id = me.id)
      and exists (select 1 from public.user_roles r where r.user_id = p.id and r.role = 'customer')
  ),
  scored as (
    select pl.id, pl.full_name,
      (select count(*) from public.orders o, wk where o.customer_id = pl.id and o.status in ('confirmed','fulfilled')
        and (o.created_at at time zone 'Africa/Lagos')::date >= wk.start) as orders,
      (select count(*) from public.daily_checkins c, wk where c.customer_id = pl.id and c.checkin_date >= wk.start) as checkins
    from players pl
  ),
  ranked as (
    select s.*, s.orders * 10 + s.checkins * 2 as points,
      rank() over (order by s.orders * 10 + s.checkins * 2 desc) as rnk
    from scored s
  )
  select r.rnk, 
    split_part(r.full_name, ' ', 1) || coalesce(' ' || upper(left(nullif(split_part(r.full_name, ' ', 2), ''), 1)) || '.', ''),
    r.orders, r.checkins, r.points, r.id = auth.uid()
  from ranked r, me
  where r.rnk <= 10 or r.id = me.id
  order by r.rnk, r.full_name;
$function$;

ALTER TABLE "public"."dashboard_message_reads"
  ADD CONSTRAINT "dashboard_message_reads_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE "public"."dashboard_message_reads"
  ADD CONSTRAINT "dashboard_message_reads_message_id_fkey" FOREIGN KEY (message_id) REFERENCES public.dashboard_messages(id) ON DELETE CASCADE;

ALTER TABLE "public"."dashboard_messages"
  ADD CONSTRAINT "dashboard_messages_sender_id_fkey" FOREIGN KEY (sender_id) REFERENCES auth.users(id) ON DELETE RESTRICT;

ALTER TABLE "public"."credit_limit_history"
  ADD CONSTRAINT "credit_limit_history_trigger_loan_id_fkey" FOREIGN KEY (trigger_loan_id) REFERENCES public.loans(id);

ALTER TABLE "public"."loan_reminder_sends"
  ADD CONSTRAINT "loan_reminder_sends_loan_id_fkey" FOREIGN KEY (loan_id) REFERENCES public.loans(id) ON DELETE CASCADE;

ALTER TABLE "public"."loan_repayments"
  ADD CONSTRAINT "loan_repayments_loan_id_fkey" FOREIGN KEY (loan_id) REFERENCES public.loans(id);

ALTER TABLE "public"."loan_restriction_exceptions"
  ADD CONSTRAINT "loan_restriction_exceptions_loan_id_fkey" FOREIGN KEY (loan_id) REFERENCES public.loans(id);

ALTER TABLE "public"."order_items"
  ADD CONSTRAINT "order_items_menu_item_id_fkey" FOREIGN KEY (menu_item_id) REFERENCES public.menu_items(id) ON DELETE SET NULL;

ALTER TABLE "public"."order_items"
  ADD CONSTRAINT "order_items_order_id_fkey" FOREIGN KEY (order_id) REFERENCES public.orders(id) ON DELETE CASCADE;

ALTER TABLE "public"."outlet_staff"
  ADD CONSTRAINT "outlet_staff_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE "public"."dashboard_messages"
  ADD CONSTRAINT "dashboard_messages_sender_outlet_id_fkey" FOREIGN KEY (sender_outlet_id) REFERENCES public.outlets(id) ON DELETE SET NULL;

ALTER TABLE "public"."dashboard_messages"
  ADD CONSTRAINT "dashboard_messages_target_outlet_id_fkey" FOREIGN KEY (target_outlet_id) REFERENCES public.outlets(id) ON DELETE SET NULL;

ALTER TABLE "public"."gift_payments"
  ADD CONSTRAINT "gift_payments_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id);

ALTER TABLE "public"."loans"
  ADD CONSTRAINT "loans_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id);

ALTER TABLE "public"."manager_push_subscriptions"
  ADD CONSTRAINT "manager_push_subscriptions_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id) ON DELETE CASCADE;

ALTER TABLE "public"."menu_items"
  ADD CONSTRAINT "menu_items_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id) ON DELETE CASCADE;

ALTER TABLE "public"."orders"
  ADD CONSTRAINT "orders_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id);

ALTER TABLE "public"."outlet_plan_prices"
  ADD CONSTRAINT "outlet_plan_prices_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id) ON DELETE CASCADE;

ALTER TABLE "public"."outlet_staff"
  ADD CONSTRAINT "outlet_staff_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id) ON DELETE CASCADE;

ALTER TABLE "public"."outlet_telegram_chats"
  ADD CONSTRAINT "outlet_telegram_chats_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id) ON DELETE CASCADE;

ALTER TABLE "public"."outlet_transfer_applications"
  ADD CONSTRAINT "outlet_transfer_applications_from_outlet_id_fkey" FOREIGN KEY (from_outlet_id) REFERENCES public.outlets(id);

ALTER TABLE "public"."outlet_transfer_applications"
  ADD CONSTRAINT "outlet_transfer_applications_to_outlet_id_fkey" FOREIGN KEY (to_outlet_id) REFERENCES public.outlets(id);

ALTER TABLE "public"."profiles"
  ADD CONSTRAINT "profiles_id_fkey" FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE "public"."profiles"
  ADD CONSTRAINT "profiles_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id);

ALTER TABLE "public"."credit_limit_history"
  ADD CONSTRAINT "credit_limit_history_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."customer_credit"
  ADD CONSTRAINT "customer_credit_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

ALTER TABLE "public"."daily_checkins"
  ADD CONSTRAINT "daily_checkins_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

ALTER TABLE "public"."gift_payments"
  ADD CONSTRAINT "gift_payments_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."loan_repayments"
  ADD CONSTRAINT "loan_repayments_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."loans"
  ADD CONSTRAINT "loans_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."manager_push_subscriptions"
  ADD CONSTRAINT "manager_push_subscriptions_user_id_fkey" FOREIGN KEY (user_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

ALTER TABLE "public"."meal_entitlements"
  ADD CONSTRAINT "meal_entitlements_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."notifications"
  ADD CONSTRAINT "notifications_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

ALTER TABLE "public"."orders"
  ADD CONSTRAINT "orders_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."otp_codes"
  ADD CONSTRAINT "otp_codes_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

ALTER TABLE "public"."outlet_transfer_applications"
  ADD CONSTRAINT "outlet_transfer_applications_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."payment_transactions"
  ADD CONSTRAINT "payment_transactions_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."referrals"
  ADD CONSTRAINT "referrals_referred_id_fkey" FOREIGN KEY (referred_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."referrals"
  ADD CONSTRAINT "referrals_referrer_id_fkey" FOREIGN KEY (referrer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."subscriptions"
  ADD CONSTRAINT "subscriptions_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."subscriptions"
  ADD CONSTRAINT "subscriptions_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id);

ALTER TABLE "public"."meal_entitlements"
  ADD CONSTRAINT "meal_entitlements_subscription_id_fkey" FOREIGN KEY (subscription_id) REFERENCES public.subscriptions(id) ON DELETE CASCADE;

ALTER TABLE "public"."orders"
  ADD CONSTRAINT "orders_subscription_id_fkey" FOREIGN KEY (subscription_id) REFERENCES public.subscriptions(id);

ALTER TABLE "public"."telegram_link_codes"
  ADD CONSTRAINT "telegram_link_codes_outlet_id_fkey" FOREIGN KEY (outlet_id) REFERENCES public.outlets(id) ON DELETE CASCADE;

ALTER TABLE "public"."telegram_order_alert_claims"
  ADD CONSTRAINT "telegram_order_alert_claims_order_id_fkey" FOREIGN KEY (order_id) REFERENCES public.orders(id) ON DELETE CASCADE;

ALTER TABLE "public"."token_accounts"
  ADD CONSTRAINT "token_accounts_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

ALTER TABLE "public"."token_ledger"
  ADD CONSTRAINT "token_ledger_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

ALTER TABLE "public"."token_transfers"
  ADD CONSTRAINT "token_transfers_recipient_id_fkey" FOREIGN KEY (recipient_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."token_transfers"
  ADD CONSTRAINT "token_transfers_sender_id_fkey" FOREIGN KEY (sender_id) REFERENCES public.profiles(id);

ALTER TABLE "public"."user_roles"
  ADD CONSTRAINT "user_roles_user_id_fkey" FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE "public"."user_roles"
  ADD CONSTRAINT "user_roles_user_id_role_key" UNIQUE (user_id, ROLE);

ALTER TABLE "public"."wallet_ledger"
  ADD CONSTRAINT "wallet_ledger_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

ALTER TABLE "public"."wallets"
  ADD CONSTRAINT "wallets_customer_id_fkey" FOREIGN KEY (customer_id) REFERENCES public.profiles(id) ON DELETE CASCADE;

CREATE INDEX dashboard_messages_created_at_idx ON public.dashboard_messages USING btree (created_at DESC);

CREATE INDEX dashboard_messages_sender_idx ON public.dashboard_messages USING btree (sender_id, created_at DESC);

CREATE INDEX dashboard_messages_target_outlet_idx ON public.dashboard_messages USING btree (target_outlet_id, created_at DESC);

CREATE INDEX gift_payments_customer_idx ON public.gift_payments USING btree (customer_id);

CREATE INDEX manager_push_subscriptions_outlet_enabled_idx ON public.manager_push_subscriptions USING btree (outlet_id, enabled);

CREATE UNIQUE INDEX outlet_staff_one_active_manager_per_outlet ON public.outlet_staff USING btree (outlet_id)
  WHERE ((staff_role = 'outlet_manager'::text) AND (status = 'active'::text));

CREATE INDEX outlet_telegram_chats_chat_idx ON public.outlet_telegram_chats USING btree (chat_id);

CREATE UNIQUE INDEX profiles_phone_unique_idx ON public.profiles USING btree (phone)
  WHERE (phone IS NOT NULL);

CREATE INDEX request_rate_limits_window_idx ON public.request_rate_limits USING btree (window_started_at);

CREATE TRIGGER normalize_and_validate_auth_email
  BEFORE INSERT OR UPDATE OF email ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.normalize_and_validate_auth_email();

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

CREATE TRIGGER prevent_locked_menu_price_edit
  BEFORE INSERT OR DELETE OR UPDATE ON public.menu_items
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_locked_outlet_manager_menu_price_edit();

CREATE TRIGGER enforce_overdue_order_lock
  BEFORE INSERT ON public.orders
  FOR EACH ROW
  EXECUTE FUNCTION public.enforce_overdue_order_lock();

CREATE TRIGGER refund_subscription_delivery
  AFTER UPDATE OF status ON public.orders
  FOR EACH ROW
  EXECUTE FUNCTION public.refund_subscription_delivery();

CREATE TRIGGER prevent_locked_plan_price_edit
  BEFORE INSERT OR DELETE OR UPDATE ON public.outlet_plan_prices
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_locked_outlet_manager_menu_price_edit();

CREATE TRIGGER guard_outlet_loan_rates
  BEFORE UPDATE ON public.outlets
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_outlet_loan_rates();

CREATE TRIGGER assign_profile_codes
  BEFORE INSERT OR UPDATE OF customer_code, referral_code ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.assign_profile_codes();

CREATE TRIGGER normalize_profile_phone
  BEFORE INSERT OR UPDATE OF phone ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.normalize_profile_phone();

CREATE TRIGGER reset_phone_verification
  BEFORE UPDATE OF phone ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.reset_phone_verification();

CREATE TRIGGER sync_transferable_tokens_on_balance_change
  BEFORE UPDATE OF available_tokens, transferable_tokens ON public.token_accounts
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_transferable_tokens_on_balance_change();

CREATE TRIGGER add_transferable_tokens_from_ledger
  AFTER INSERT ON public.token_ledger
  FOR EACH ROW
  EXECUTE FUNCTION public.add_transferable_tokens_from_ledger();

CREATE TRIGGER freeze_transfers_for_overdue_loans
  BEFORE INSERT ON public.token_transfers
  FOR EACH ROW
  EXECUTE FUNCTION public.freeze_transfers_for_overdue_loans();

CREATE TRIGGER require_transferable_tokens_for_transfer
  BEFORE INSERT OR UPDATE OF status ON public.token_transfers
  FOR EACH ROW
  EXECUTE FUNCTION public.require_transferable_tokens_for_transfer();

CREATE POLICY "active account access" ON "public"."audit_logs"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read audit logs" ON "public"."audit_logs"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "active account access" ON "public"."credit_limit_history"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all limit history" ON "public"."credit_limit_history"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own limit history" ON "public"."credit_limit_history"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "active account access" ON "public"."customer_credit"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all credit" ON "public"."customer_credit"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own credit" ON "public"."customer_credit"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet credit" ON "public"."customer_credit"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.profiles p
  WHERE ((p.id = customer_credit.customer_id) AND public.is_outlet_staff(p.outlet_id)))));

CREATE POLICY "active account access" ON "public"."daily_checkins"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all checkins" ON "public"."daily_checkins"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own checkins" ON "public"."daily_checkins"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "active account access" ON "public"."dashboard_message_reads"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "users mark readable messages" ON "public"."dashboard_message_reads"
  FOR INSERT
  TO "authenticated"
  WITH CHECK (((user_id = auth.uid()) AND public.can_read_dashboard_message(message_id)));

CREATE POLICY "users read their message receipts" ON "public"."dashboard_message_reads"
  FOR SELECT
  TO "authenticated"
  USING ((user_id = auth.uid()));

CREATE POLICY "users update their message receipts" ON "public"."dashboard_message_reads"
  FOR UPDATE
  TO "authenticated"
  USING ((user_id = auth.uid()))
  WITH CHECK (((user_id = auth.uid()) AND public.can_read_dashboard_message(message_id)));

CREATE POLICY "active account access" ON "public"."dashboard_messages"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "dashboard participants read messages" ON "public"."dashboard_messages"
  FOR SELECT
  TO "authenticated"
  USING (public.can_read_dashboard_message(id));

CREATE POLICY "dashboard users send permitted messages" ON "public"."dashboard_messages"
  FOR INSERT
  TO "authenticated"
  WITH
    CHECK
    (((sender_id = auth.uid()) AND ((public.is_central_admin() AND (sender_outlet_id IS NULL) AND ((recipient_scope = 'headquarters'::text) OR (recipient_scope =
    'all_outlets'::text) OR ((recipient_scope = 'outlet'::text) AND (target_outlet_id IS
    NOT NULL)))) OR
    (public.is_outlet_staff(sender_outlet_id) AND (sender_outlet_id = public.my_outlet_id()) AND (recipient_scope = 'headquarters'::text) AND (target_outlet_id IS NULL)))));

CREATE POLICY "active account access" ON "public"."email_send_claims"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "active account access" ON "public"."gift_payments"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "active account access" ON "public"."loan_reminder_sends"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "active account access" ON "public"."loan_repayments"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all repayments" ON "public"."loan_repayments"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own repayments" ON "public"."loan_repayments"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet repayments" ON "public"."loan_repayments"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.profiles p
  WHERE ((p.id = loan_repayments.customer_id) AND public.is_outlet_staff(p.outlet_id)))));

CREATE POLICY "HQ or borrower reads exceptions" ON "public"."loan_restriction_exceptions"
  FOR SELECT
  TO "authenticated"
  USING ((public.is_central_admin() OR (EXISTS ( SELECT 1
   FROM public.loans l
  WHERE ((l.id = loan_restriction_exceptions.loan_id) AND (l.customer_id = auth.uid()))))));

CREATE POLICY "active account access" ON "public"."loan_restriction_exceptions"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "active account access" ON "public"."loans"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all loans" ON "public"."loans"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own loans" ON "public"."loans"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet loans" ON "public"."loans"
  FOR SELECT
  TO "authenticated"
  USING (public.is_outlet_staff(outlet_id));

CREATE POLICY "managers read own push subscriptions" ON "public"."manager_push_subscriptions"
  FOR SELECT
  TO "authenticated"
  USING (((auth.uid() = user_id) OR public.is_central_admin()));

CREATE POLICY "managers refresh own push subscriptions" ON "public"."manager_push_subscriptions"
  FOR UPDATE
  TO "authenticated"
  USING (((auth.uid() = user_id) AND (public.is_central_admin() OR public.is_outlet_manager(outlet_id))))
  WITH CHECK (((auth.uid() = user_id) AND (public.is_central_admin() OR public.is_outlet_manager(outlet_id)) AND (EXISTS ( SELECT 1
   FROM public.outlets o
  WHERE ((o.id = manager_push_subscriptions.outlet_id) AND (o.manager_push_policy = 'on'::text))))));

CREATE POLICY "managers register own push subscriptions" ON "public"."manager_push_subscriptions"
  FOR INSERT
  TO "authenticated"
  WITH CHECK (((auth.uid() = user_id) AND (public.is_central_admin() OR public.is_outlet_manager(outlet_id)) AND (EXISTS ( SELECT 1
   FROM public.outlets o
  WHERE ((o.id = manager_push_subscriptions.outlet_id) AND (o.manager_push_policy = 'on'::text))))));

CREATE POLICY "managers remove own push subscriptions" ON "public"."manager_push_subscriptions"
  FOR DELETE
  TO "authenticated"
  USING (((auth.uid() = user_id) OR public.is_central_admin()));

CREATE POLICY "active account access" ON "public"."meal_entitlements"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all entitlements" ON "public"."meal_entitlements"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own entitlements" ON "public"."meal_entitlements"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet entitlements" ON "public"."meal_entitlements"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.profiles p
  WHERE ((p.id = meal_entitlements.customer_id) AND public.is_outlet_staff(p.outlet_id)))));

CREATE POLICY "active account access" ON "public"."menu_items"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins manage all menus" ON "public"."menu_items"
  FOR ALL
  TO "authenticated"
  USING (public.is_central_admin())
  WITH CHECK (public.is_central_admin());

CREATE POLICY "outlet managers manage own menu" ON "public"."menu_items"
  FOR ALL
  TO "authenticated"
  USING (public.is_outlet_manager(outlet_id))
  WITH CHECK (public.is_outlet_manager(outlet_id));

CREATE POLICY "outlet members read menu items" ON "public"."menu_items"
  FOR SELECT
  TO "authenticated"
  USING (((outlet_id = ( SELECT public.my_profile_outlet_id() AS my_profile_outlet_id)) OR public.is_outlet_staff(outlet_id) OR public.is_central_admin()));

CREATE POLICY "active account access" ON "public"."notifications"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all notifications" ON "public"."notifications"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own notifications" ON "public"."notifications"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "customers update own notifications" ON "public"."notifications"
  FOR UPDATE
  TO "authenticated"
  USING ((auth.uid() = customer_id))
  WITH CHECK ((auth.uid() = customer_id));

CREATE POLICY "active account access" ON "public"."order_items"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all order items" ON "public"."order_items"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own order items" ON "public"."order_items"
  FOR SELECT
  TO "authenticated"
  USING ((order_id IN ( SELECT orders.id
   FROM public.orders
  WHERE (orders.customer_id = auth.uid()))));

CREATE POLICY "staff read outlet order items" ON "public"."order_items"
  FOR SELECT
  TO "authenticated"
  USING ((order_id IN ( SELECT o.id
   FROM public.orders o
  WHERE (public.is_outlet_staff(o.outlet_id) OR public.is_central_admin()))));

CREATE POLICY "active account access" ON "public"."orders"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all orders" ON "public"."orders"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own orders" ON "public"."orders"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet orders" ON "public"."orders"
  FOR SELECT
  TO "authenticated"
  USING ((public.is_outlet_staff(outlet_id) OR public.is_central_admin()));

CREATE POLICY "active account access" ON "public"."otp_codes"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read otp rows" ON "public"."otp_codes"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own otp rows" ON "public"."otp_codes"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "active account access" ON "public"."outlet_plan_prices"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "active plan prices readable by everyone" ON "public"."outlet_plan_prices"
  FOR SELECT
  TO PUBLIC
  USING ((is_active = true));

CREATE POLICY "admins manage all prices" ON "public"."outlet_plan_prices"
  FOR ALL
  TO "authenticated"
  USING (public.is_central_admin())
  WITH CHECK (public.is_central_admin());

CREATE POLICY "outlet managers manage own prices" ON "public"."outlet_plan_prices"
  FOR ALL
  TO "authenticated"
  USING (public.is_outlet_manager(outlet_id))
  WITH CHECK (public.is_outlet_manager(outlet_id));

CREATE POLICY "active account access" ON "public"."outlet_staff"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins manage outlet staff" ON "public"."outlet_staff"
  FOR ALL
  TO "authenticated"
  USING (public.is_central_admin())
  WITH CHECK (public.is_central_admin());

CREATE POLICY "staff read own assignments" ON "public"."outlet_staff"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = user_id));

CREATE POLICY "active account access" ON "public"."outlet_transfer_applications"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins manage applications" ON "public"."outlet_transfer_applications"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "admins update applications" ON "public"."outlet_transfer_applications"
  FOR UPDATE
  TO "authenticated"
  USING (public.is_central_admin())
  WITH CHECK (public.is_central_admin());

CREATE POLICY "customers read own applications" ON "public"."outlet_transfer_applications"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "active account access" ON "public"."outlets"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "outlets readable by everyone" ON "public"."outlets"
  FOR SELECT
  TO PUBLIC
  USING (true);

CREATE POLICY "active account access" ON "public"."payment_transactions"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all payments" ON "public"."payment_transactions"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own payments" ON "public"."payment_transactions"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet payments" ON "public"."payment_transactions"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.profiles p
  WHERE ((p.id = payment_transactions.customer_id) AND public.is_outlet_staff(p.outlet_id)))));

CREATE POLICY "active profile edits" ON "public"."profiles"
  AS RESTRICTIVE
  FOR UPDATE
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all profiles" ON "public"."profiles"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own profile" ON "public"."profiles"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = id));

CREATE POLICY "customers update own profile" ON "public"."profiles"
  FOR UPDATE
  TO "authenticated"
  USING ((auth.uid() = id))
  WITH CHECK (((auth.uid() = id) AND (outlet_id = public.my_outlet_id()) AND (customer_code = ( SELECT profiles_1.customer_code
   FROM public.profiles profiles_1
  WHERE (profiles_1.id = auth.uid()))) AND (referral_code = ( SELECT profiles_1.referral_code
   FROM public.profiles profiles_1
  WHERE (profiles_1.id = auth.uid())))));

CREATE POLICY "staff read outlet customer profiles" ON "public"."profiles"
  FOR SELECT
  TO "authenticated"
  USING (((outlet_id IS NOT NULL) AND public.is_outlet_staff(outlet_id)));

CREATE POLICY "active account access" ON "public"."referrals"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all referrals" ON "public"."referrals"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "referred reads own referral row" ON "public"."referrals"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = referred_id));

CREATE POLICY "referrer reads own referrals" ON "public"."referrals"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = referrer_id));

CREATE POLICY "active account access" ON "public"."request_rate_limits"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "active account access" ON "public"."subscriptions"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all subscriptions" ON "public"."subscriptions"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers cancel own subscription" ON "public"."subscriptions"
  FOR UPDATE
  TO "authenticated"
  USING (((auth.uid() = customer_id) AND (status = 'awaiting_payment'::text)))
  WITH CHECK (((auth.uid() = customer_id) AND (status = ANY (ARRAY['awaiting_payment'::text, 'cancelled'::text]))));

CREATE POLICY "customers create own subscription rows" ON "public"."subscriptions"
  FOR INSERT
  TO "authenticated"
  WITH CHECK (((auth.uid() = customer_id) AND (status = 'awaiting_payment'::text) AND (outlet_id = public.my_outlet_id())));

CREATE POLICY "customers read own subscriptions" ON "public"."subscriptions"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff manage outlet subscriptions" ON "public"."subscriptions"
  FOR UPDATE
  TO "authenticated"
  USING ((public.is_outlet_staff(outlet_id) OR public.is_central_admin()))
  WITH CHECK ((public.is_outlet_staff(outlet_id) OR public.is_central_admin()));

CREATE POLICY "staff read outlet subscriptions" ON "public"."subscriptions"
  FOR SELECT
  TO "authenticated"
  USING (public.is_outlet_staff(outlet_id));

CREATE POLICY "active account access" ON "public"."system_config"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read system config" ON "public"."system_config"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "active account access" ON "public"."token_accounts"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all token accounts" ON "public"."token_accounts"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own token account" ON "public"."token_accounts"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet token accounts" ON "public"."token_accounts"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.profiles p
  WHERE ((p.id = token_accounts.customer_id) AND public.is_outlet_staff(p.outlet_id)))));

CREATE POLICY "active account access" ON "public"."token_ledger"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all token ledgers" ON "public"."token_ledger"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own token ledger" ON "public"."token_ledger"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet token ledgers" ON "public"."token_ledger"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.profiles p
  WHERE ((p.id = token_ledger.customer_id) AND public.is_outlet_staff(p.outlet_id)))));

CREATE POLICY "active account access" ON "public"."token_transfers"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all transfers" ON "public"."token_transfers"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "parties read own transfers" ON "public"."token_transfers"
  FOR SELECT
  TO "authenticated"
  USING (((auth.uid() = sender_id) OR (auth.uid() = recipient_id)));

CREATE POLICY "staff read outlet transfers" ON "public"."token_transfers"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.profiles p
  WHERE ((p.id = ANY (ARRAY[token_transfers.sender_id, token_transfers.recipient_id])) AND public.is_outlet_staff(p.outlet_id)))));

CREATE POLICY "active account access" ON "public"."user_roles"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins manage roles" ON "public"."user_roles"
  FOR ALL
  TO "authenticated"
  USING (public.is_central_admin())
  WITH CHECK (public.is_central_admin());

CREATE POLICY "users read own roles" ON "public"."user_roles"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = user_id));

CREATE POLICY "active account access" ON "public"."wallet_ledger"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all wallet ledgers" ON "public"."wallet_ledger"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own wallet ledger" ON "public"."wallet_ledger"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet wallet ledgers" ON "public"."wallet_ledger"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.profiles p
  WHERE ((p.id = wallet_ledger.customer_id) AND public.is_outlet_staff(p.outlet_id)))));

CREATE POLICY "active account access" ON "public"."wallets"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "admins read all wallets" ON "public"."wallets"
  FOR SELECT
  TO "authenticated"
  USING (public.is_central_admin());

CREATE POLICY "customers read own wallet" ON "public"."wallets"
  FOR SELECT
  TO "authenticated"
  USING ((auth.uid() = customer_id));

CREATE POLICY "staff read outlet wallets" ON "public"."wallets"
  FOR SELECT
  TO "authenticated"
  USING ((EXISTS ( SELECT 1
   FROM public.profiles p
  WHERE ((p.id = wallets.customer_id) AND public.is_outlet_staff(p.outlet_id)))));

CREATE POLICY "active storage access" ON "storage"."objects"
  AS RESTRICTIVE
  FOR ALL
  TO "authenticated"
  USING (public.is_active_user())
  WITH CHECK (public.is_active_user());

CREATE POLICY "dashboard participants download attachments" ON "storage"."objects"
  FOR SELECT
  TO "authenticated"
  USING (((bucket_id = 'dashboard-attachments'::text) AND (EXISTS ( SELECT 1
   FROM public.dashboard_messages m
  WHERE ((m.attachment_path = objects.name) AND public.can_read_dashboard_message(m.id))))));

CREATE POLICY "dashboard users remove their staged attachments" ON "storage"."objects"
  FOR DELETE
  TO "authenticated"
  USING
    (((bucket_id = 'dashboard-attachments'::text) AND (owner_id = ( SELECT (auth.uid())::text AS uid)) AND ((storage.foldername(name))[1] = ( SELECT (auth.uid())::text AS uid))));

CREATE POLICY "dashboard users upload their attachments" ON "storage"."objects"
  FOR INSERT
  TO "authenticated"
  WITH
    CHECK
    (((bucket_id = 'dashboard-attachments'::text) AND (name ~~ ((auth.uid())::text || '/%'::text)) AND (public.is_central_admin() OR
    public.is_outlet_staff(public.my_outlet_id()))));

CREATE POLICY "delete own avatar" ON "storage"."objects"
  FOR DELETE
  TO "authenticated"
  USING (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

CREATE POLICY "owners read own avatars" ON "storage"."objects"
  FOR SELECT
  TO "authenticated"
  USING (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

CREATE POLICY "update own avatar" ON "storage"."objects"
  FOR UPDATE
  TO "authenticated"
  USING (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)))
  WITH CHECK (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

CREATE POLICY "upload own avatar" ON "storage"."objects"
  FOR INSERT
  TO "authenticated"
  WITH CHECK (((bucket_id = 'avatars'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

COMMENT ON EXTENSION "pg_cron" IS 'Job scheduler for PostgreSQL';

COMMENT ON EXTENSION "pg_net" IS 'Async HTTP';

GRANT EXECUTE ON FUNCTION "public"."accrue_loan_overdue"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."accrue_loan_overdue"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."accrue_loan_overdue"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."accrue_loan_overdue"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."activate_subscription"(uuid, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."activate_subscription"(uuid, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."activate_subscription"(uuid, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."activate_subscription"(uuid, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."add_transferable_tokens_from_ledger"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."add_transferable_tokens_from_ledger"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."add_transferable_tokens_from_ledger"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."add_transferable_tokens_from_ledger"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_adjust_balances"(uuid, bigint, bigint, text, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_adjust_balances"(uuid, bigint, bigint, text, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_adjust_balances"(uuid, bigint, bigint, text, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_adjust_balances"(uuid, bigint, bigint, text, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_adjust_credit_limit"(uuid, bigint, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_adjust_credit_limit"(uuid, bigint, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_adjust_credit_limit"(uuid, bigint, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_adjust_credit_limit"(uuid, bigint, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_clear_manager_role"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_clear_manager_role"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_clear_manager_role"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_clear_manager_role"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_delete_customer"(uuid, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_delete_customer"(uuid, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_delete_customer"(uuid, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_delete_customer"(uuid, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_delete_outlet"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_delete_outlet"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_delete_outlet"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_delete_outlet"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_remove_outlet_manager"(uuid, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_remove_outlet_manager"(uuid, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_remove_outlet_manager"(uuid, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_remove_outlet_manager"(uuid, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_replace_outlet_manager"(uuid, uuid, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_replace_outlet_manager"(uuid, uuid, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_replace_outlet_manager"(uuid, uuid, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_replace_outlet_manager"(uuid, uuid, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_set_account_status"(uuid, boolean, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_set_account_status"(uuid, boolean, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_account_status"(uuid, boolean, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_account_status"(uuid, boolean, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_set_loan_restriction_exception"(uuid, boolean, boolean, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_set_loan_restriction_exception"(uuid, boolean, boolean, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_loan_restriction_exception"(uuid, boolean, boolean, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_loan_restriction_exception"(uuid, boolean, boolean, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_manager_suspension"(uuid, boolean, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_set_outlet_manager_suspension"(uuid, boolean, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_manager_suspension"(uuid, boolean, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_manager_suspension"(uuid, boolean, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_meal_cap"(uuid, bigint) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_set_outlet_meal_cap"(uuid, bigint) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_meal_cap"(uuid, bigint) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_meal_cap"(uuid, bigint) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_price_edit_lock"(uuid, boolean, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_set_outlet_price_edit_lock"(uuid, boolean, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_price_edit_lock"(uuid, boolean, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_price_edit_lock"(uuid, boolean, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_push_policy"(uuid, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_set_outlet_push_policy"(uuid, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_push_policy"(uuid, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_set_outlet_push_policy"(uuid, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."admin_update_outlet_details"(uuid, jsonb) TO "authenticated";

REVOKE ALL ON FUNCTION "public"."admin_update_outlet_details"(uuid, jsonb) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_update_outlet_details"(uuid, jsonb) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."admin_update_outlet_details"(uuid, jsonb) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."apply_loan_repayment"(uuid, uuid, bigint, text, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."apply_loan_repayment"(uuid, uuid, bigint, text, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."apply_loan_repayment"(uuid, uuid, bigint, text, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."apply_loan_repayment"(uuid, uuid, bigint, text, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."apply_outlet_transfer"(uuid, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."apply_outlet_transfer"(uuid, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."apply_outlet_transfer"(uuid, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."apply_outlet_transfer"(uuid, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."apply_wallet_funding"(uuid, bigint, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."apply_wallet_funding"(uuid, bigint, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."apply_wallet_funding"(uuid, bigint, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."apply_wallet_funding"(uuid, bigint, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."apply_wallet_refund"(uuid, bigint, text, uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."apply_wallet_refund"(uuid, bigint, text, uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."apply_wallet_refund"(uuid, bigint, text, uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."apply_wallet_refund"(uuid, bigint, text, uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."assign_profile_codes"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."assign_profile_codes"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."assign_profile_codes"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."assign_profile_codes"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."can_read_dashboard_message"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."can_read_dashboard_message"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."can_read_dashboard_message"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."can_read_dashboard_message"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."cancel_order"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."cancel_order"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."cancel_order"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."cancel_order"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."claim_daily_checkin"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."claim_daily_checkin"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."claim_daily_checkin"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."claim_daily_checkin"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."consume_request_budget"(text, integer, integer) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."consume_request_budget"(text, integer, integer) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."consume_request_budget"(text, integer, integer) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."consume_request_budget"(text, integer, integer) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."consume_telegram_link_code"(text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."consume_telegram_link_code"(text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."consume_telegram_link_code"(text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."consume_telegram_link_code"(text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."credit_purchased_tokens"(uuid, bigint, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."credit_purchased_tokens"(uuid, bigint, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."credit_purchased_tokens"(uuid, bigint, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."credit_purchased_tokens"(uuid, bigint, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."customer_loan_restrictions"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."customer_loan_restrictions"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."customer_loan_restrictions"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."customer_loan_restrictions"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."due_loan_reminders"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."due_loan_reminders"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."due_loan_reminders"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."due_loan_reminders"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."enforce_overdue_order_lock"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."enforce_overdue_order_lock"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."enforce_overdue_order_lock"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."enforce_overdue_order_lock"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."freeze_transfers_for_overdue_loans"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."freeze_transfers_for_overdue_loans"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."freeze_transfers_for_overdue_loans"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."freeze_transfers_for_overdue_loans"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."fulfill_order"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."fulfill_order"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."fulfill_order"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."fulfill_order"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."get_config"(text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."get_config"(text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_config"(text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."get_config"(text) TO "service_role";

REVOKE ALL ON FUNCTION "public"."guard_outlet_loan_rates"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."guard_outlet_loan_rates"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."guard_outlet_loan_rates"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."handle_new_user"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."handle_new_user"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."handle_new_user"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."handle_new_user"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."has_role"(uuid, public.app_role) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."has_role"(uuid, public.app_role) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."has_role"(uuid, public.app_role) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."has_role"(uuid, public.app_role) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."is_active_user"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."is_active_user"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."is_active_user"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."is_active_user"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."is_central_admin"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."is_central_admin"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."is_central_admin"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."is_central_admin"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."is_outlet_manager"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."is_outlet_manager"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."is_outlet_manager"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."is_outlet_manager"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."is_outlet_staff"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."is_outlet_staff"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."is_outlet_staff"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."is_outlet_staff"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."issue_sms_otp"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."issue_sms_otp"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."issue_sms_otp"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."issue_sms_otp"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."loan_outstanding_kobo"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."loan_outstanding_kobo"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."loan_outstanding_kobo"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."loan_outstanding_kobo"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."lock_referral_reward"(uuid, uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."lock_referral_reward"(uuid, uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."lock_referral_reward"(uuid, uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."lock_referral_reward"(uuid, uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."my_outlet_id"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."my_outlet_id"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."my_outlet_id"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."my_outlet_id"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."my_profile_outlet_id"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."my_profile_outlet_id"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."my_profile_outlet_id"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."my_profile_outlet_id"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."normalize_and_validate_auth_email"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."normalize_and_validate_auth_email"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."normalize_and_validate_auth_email"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."normalize_and_validate_auth_email"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."normalize_nigerian_phone"(text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."normalize_nigerian_phone"(text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."normalize_nigerian_phone"(text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."normalize_nigerian_phone"(text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."normalize_profile_phone"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."normalize_profile_phone"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."normalize_profile_phone"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."normalize_profile_phone"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."overdue_loan_warnings"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."overdue_loan_warnings"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."overdue_loan_warnings"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."overdue_loan_warnings"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."pay_subscription_from_wallet"(uuid, uuid, bigint) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."pay_subscription_from_wallet"(uuid, uuid, bigint) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."pay_subscription_from_wallet"(uuid, uuid, bigint) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."pay_subscription_from_wallet"(uuid, uuid, bigint) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."place_order"(jsonb, text, uuid, integer) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."place_order"(jsonb, text, uuid, integer) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."place_order"(jsonb, text, uuid, integer) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."place_order"(jsonb, text, uuid, integer) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."place_order_with_fulfillment"(jsonb, text, text, text, bigint, uuid, integer, bigint) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."place_order_with_fulfillment"(jsonb, text, text, text, bigint, uuid, integer, bigint) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."place_order_with_fulfillment"(jsonb, text, text, text, bigint, uuid, integer, bigint) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."place_order_with_fulfillment"(jsonb, text, text, text, bigint, uuid, integer, bigint) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."place_order_with_rate_quote"(jsonb, text, text, text, bigint, uuid, integer, bigint, integer) TO "authenticated";

REVOKE ALL ON FUNCTION "public"."place_order_with_rate_quote"(jsonb, text, text, text, bigint, uuid, integer, bigint, integer) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."place_order_with_rate_quote"(jsonb, text, text, text, bigint, uuid, integer, bigint, integer) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."place_order_with_rate_quote"(jsonb, text, text, text, bigint, uuid, integer, bigint, integer) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."prepare_card_order"(uuid, jsonb, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."prepare_card_order"(uuid, jsonb, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."prepare_card_order"(uuid, jsonb, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."prepare_card_order"(uuid, jsonb, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."prepare_gift_payment"(text, jsonb) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."prepare_gift_payment"(text, jsonb) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."prepare_gift_payment"(text, jsonb) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."prepare_gift_payment"(text, jsonb) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."prepare_subscription_payment"(uuid, uuid, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."prepare_subscription_payment"(uuid, uuid, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."prepare_subscription_payment"(uuid, uuid, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."prepare_subscription_payment"(uuid, uuid, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."prevent_locked_outlet_manager_menu_price_edit"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."prevent_locked_outlet_manager_menu_price_edit"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."prevent_locked_outlet_manager_menu_price_edit"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."prevent_locked_outlet_manager_menu_price_edit"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."process_overdue_loans"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."process_overdue_loans"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."process_overdue_loans"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."process_overdue_loans"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."refresh_customer_outstanding"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."refresh_customer_outstanding"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."refresh_customer_outstanding"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."refresh_customer_outstanding"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."refund_subscription_delivery"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."refund_subscription_delivery"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."refund_subscription_delivery"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."refund_subscription_delivery"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."remove_pending_subscription"(uuid, uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."remove_pending_subscription"(uuid, uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."remove_pending_subscription"(uuid, uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."remove_pending_subscription"(uuid, uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."repay_loan"(uuid, bigint) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."repay_loan"(uuid, bigint) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."repay_loan"(uuid, bigint) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."repay_loan"(uuid, bigint) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."request_otp"(text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."request_otp"(text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."request_otp"(text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."request_otp"(text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."require_active_user"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."require_active_user"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."require_active_user"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."require_active_user"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."require_transferable_tokens_for_transfer"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."require_transferable_tokens_for_transfer"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."require_transferable_tokens_for_transfer"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."require_transferable_tokens_for_transfer"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."reset_phone_verification"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."reset_phone_verification"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."reset_phone_verification"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."reset_phone_verification"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."set_outlet_delivery_fee"(uuid, bigint) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."set_outlet_delivery_fee"(uuid, bigint) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."set_outlet_delivery_fee"(uuid, bigint) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."set_outlet_delivery_fee"(uuid, bigint) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."settle_verified_gift"(text, bigint, text, jsonb) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."settle_verified_gift"(text, bigint, text, jsonb) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."settle_verified_gift"(text, bigint, text, jsonb) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."settle_verified_gift"(text, bigint, text, jsonb) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."settle_verified_payment"(text, bigint, text, jsonb) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."settle_verified_payment"(text, bigint, text, jsonb) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."settle_verified_payment"(text, bigint, text, jsonb) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."settle_verified_payment"(text, bigint, text, jsonb) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."sync_transferable_tokens_on_balance_change"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."sync_transferable_tokens_on_balance_change"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."sync_transferable_tokens_on_balance_change"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."sync_transferable_tokens_on_balance_change"() TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."transfer_tokens"(text, bigint, text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."transfer_tokens"(text, bigint, text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."transfer_tokens"(text, bigint, text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."transfer_tokens"(text, bigint, text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."unlock_referral_reward"(uuid) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."unlock_referral_reward"(uuid) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."unlock_referral_reward"(uuid) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."unlock_referral_reward"(uuid) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."verify_otp"(text) TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."verify_otp"(text) FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."verify_otp"(text) TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."verify_otp"(text) TO "service_role";

GRANT EXECUTE ON FUNCTION "public"."weekly_leaderboard"() TO PUBLIC, "anon", "authenticated";

REVOKE ALL ON FUNCTION "public"."weekly_leaderboard"() FROM "postgres";

GRANT EXECUTE ON FUNCTION "public"."weekly_leaderboard"() TO "postgres";

GRANT EXECUTE ON FUNCTION "public"."weekly_leaderboard"() TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."audit_logs" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."audit_logs" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."audit_logs" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."audit_logs" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."credit_limit_history" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."credit_limit_history" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."credit_limit_history" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."credit_limit_history" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."customer_credit" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."customer_credit" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."customer_credit" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."customer_credit" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."daily_checkins" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."daily_checkins" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."daily_checkins" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."daily_checkins" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."dashboard_message_reads" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."dashboard_message_reads" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."dashboard_message_reads" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."dashboard_message_reads" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."dashboard_messages" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."dashboard_messages" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."dashboard_messages" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."dashboard_messages" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."email_send_claims" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."email_send_claims" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."email_send_claims" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."email_send_claims" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."gift_payments" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."gift_payments" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."gift_payments" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."gift_payments" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loan_reminder_sends" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."loan_reminder_sends" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loan_reminder_sends" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loan_reminder_sends" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loan_repayments" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."loan_repayments" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loan_repayments" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loan_repayments" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loan_restriction_exceptions" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."loan_restriction_exceptions" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loan_restriction_exceptions" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loan_restriction_exceptions" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loans" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."loans" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loans" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."loans" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."manager_push_subscriptions" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."manager_push_subscriptions" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."manager_push_subscriptions" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."manager_push_subscriptions" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."meal_entitlements" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."meal_entitlements" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."meal_entitlements" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."meal_entitlements" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."menu_items" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."menu_items" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."menu_items" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."menu_items" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."notifications" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."notifications" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."notifications" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."notifications" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."order_items" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."order_items" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."order_items" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."order_items" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."orders" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."orders" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."orders" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."orders" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."otp_codes" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."otp_codes" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."otp_codes" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."otp_codes" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_plan_prices" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."outlet_plan_prices" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_plan_prices" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_plan_prices" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_staff" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."outlet_staff" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_staff" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_staff" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_telegram_chats" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."outlet_telegram_chats" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_telegram_chats" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_telegram_chats" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_transfer_applications" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."outlet_transfer_applications" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_transfer_applications" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlet_transfer_applications" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlets" TO "anon";

REVOKE ALL ("loan_rate_14d_pct") ON TABLE "public"."outlets" FROM "authenticated";

GRANT SELECT ("loan_rate_14d_pct") ON TABLE "public"."outlets" TO "authenticated";

REVOKE ALL ("loan_rate_30d_pct") ON TABLE "public"."outlets" FROM "authenticated";

GRANT SELECT ("loan_rate_30d_pct") ON TABLE "public"."outlets" TO "authenticated";

REVOKE ALL ("loan_rate_7d_pct") ON TABLE "public"."outlets" FROM "authenticated";

GRANT SELECT ("loan_rate_7d_pct") ON TABLE "public"."outlets" TO "authenticated";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlets" TO "authenticated";

REVOKE ALL ON TABLE "public"."outlets" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlets" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."outlets" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."payment_transactions" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."payment_transactions" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."payment_transactions" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."payment_transactions" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."profiles" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."profiles" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."profiles" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."profiles" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."referrals" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."referrals" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."referrals" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."referrals" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."request_rate_limits" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."request_rate_limits" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."request_rate_limits" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."request_rate_limits" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."subscriptions" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."subscriptions" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."subscriptions" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."subscriptions" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."system_config" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."system_config" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."system_config" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."system_config" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."telegram_link_codes" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."telegram_link_codes" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."telegram_link_codes" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."telegram_link_codes" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."telegram_order_alert_claims" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."telegram_order_alert_claims" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."telegram_order_alert_claims" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."telegram_order_alert_claims" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."token_accounts" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."token_accounts" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."token_accounts" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."token_accounts" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."token_ledger" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."token_ledger" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."token_ledger" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."token_ledger" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."token_transfers" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."token_transfers" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."token_transfers" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."token_transfers" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."user_roles" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."user_roles" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."user_roles" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."user_roles" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."wallet_ledger" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."wallet_ledger" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."wallet_ledger" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."wallet_ledger" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."wallets" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."wallets" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."wallets" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."wallets" TO "service_role";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."web_push_vapid_keys" TO "anon", "authenticated";

REVOKE ALL ON TABLE "public"."web_push_vapid_keys" FROM "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."web_push_vapid_keys" TO "postgres";

GRANT DELETE, INSERT, MAINTAIN, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE "public"."web_push_vapid_keys" TO "service_role";


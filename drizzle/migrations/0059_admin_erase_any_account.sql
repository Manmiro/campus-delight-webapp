CREATE OR REPLACE FUNCTION public.admin_erase_account(p_user uuid, p_reason text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_profile record;
  v_has_history boolean;
  v_wallet bigint;
  v_avail bigint;
  v_locked bigint;
BEGIN
  IF NOT public.is_central_admin() THEN
    RAISE EXCEPTION 'Forbidden: central administrators only';
  END IF;
  IF p_user IS NULL THEN RAISE EXCEPTION 'Account is required'; END IF;
  IF p_user = auth.uid() THEN RAISE EXCEPTION 'You cannot delete your own Headquarters account'; END IF;
  IF p_reason IS NULL OR btrim(p_reason) = '' THEN RAISE EXCEPTION 'A reason is required'; END IF;
  IF length(btrim(p_reason)) > 500 THEN RAISE EXCEPTION 'Reason must be 500 characters or fewer'; END IF;

  SELECT id, full_name, email, phone, customer_code INTO v_profile
  FROM public.profiles WHERE id = p_user FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Account not found'; END IF;

  IF EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = p_user AND role = 'central_admin')
     AND (SELECT count(*) FROM public.user_roles WHERE role = 'central_admin' AND user_id <> p_user) = 0 THEN
    RAISE EXCEPTION 'The last Headquarters account cannot be deleted';
  END IF;

  SELECT balance_kobo INTO v_wallet FROM public.wallets WHERE customer_id = p_user;
  SELECT available_tokens, locked_tokens INTO v_avail, v_locked FROM public.token_accounts WHERE customer_id = p_user;

  v_has_history :=
    EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = p_user AND role <> 'customer')
    OR EXISTS (SELECT 1 FROM public.outlet_staff WHERE user_id = p_user)
    OR EXISTS (SELECT 1 FROM public.dashboard_messages WHERE sender_id = p_user)
    OR coalesce(v_wallet,0) <> 0 OR coalesce(v_avail,0) <> 0 OR coalesce(v_locked,0) <> 0
    OR EXISTS (SELECT 1 FROM public.orders WHERE customer_id = p_user)
    OR EXISTS (SELECT 1 FROM public.subscriptions WHERE customer_id = p_user)
    OR EXISTS (SELECT 1 FROM public.loans WHERE customer_id = p_user)
    OR EXISTS (SELECT 1 FROM public.loan_repayments WHERE customer_id = p_user)
    OR EXISTS (SELECT 1 FROM public.payment_transactions WHERE customer_id = p_user)
    OR EXISTS (SELECT 1 FROM public.gift_payments WHERE customer_id = p_user)
    OR EXISTS (SELECT 1 FROM public.outlet_transfer_applications WHERE customer_id = p_user)
    OR EXISTS (SELECT 1 FROM public.referrals WHERE referrer_id = p_user OR referred_id = p_user)
    OR EXISTS (SELECT 1 FROM public.token_transfers WHERE sender_id = p_user OR recipient_id = p_user)
    OR EXISTS (SELECT 1 FROM public.wallet_ledger WHERE customer_id = p_user)
    OR EXISTS (SELECT 1 FROM public.token_ledger WHERE customer_id = p_user AND tx_type <> 'welcome')
    OR EXISTS (SELECT 1 FROM public.credit_limit_history WHERE customer_id = p_user)
    OR EXISTS (SELECT 1 FROM public.meal_entitlements WHERE customer_id = p_user);

  INSERT INTO public.audit_logs (actor_id, action, entity, entity_id, details)
  VALUES (auth.uid(), CASE WHEN v_has_history THEN 'anonymise_account' ELSE 'delete_customer' END,
    'profiles', p_user::text,
    jsonb_build_object('customer_code', v_profile.customer_code, 'reason', btrim(p_reason)));

  IF NOT v_has_history THEN
    DELETE FROM public.profiles WHERE id = p_user;
    RETURN jsonb_build_object('user_id', p_user, 'mode', 'deleted');
  END IF;

  DELETE FROM public.manager_push_subscriptions WHERE user_id = p_user;
  DELETE FROM public.otp_codes WHERE customer_id = p_user;
  DELETE FROM public.outlet_staff WHERE user_id = p_user;
  DELETE FROM public.user_roles WHERE user_id = p_user AND role <> 'customer';
  UPDATE public.notifications SET title = 'Removed', body = '' WHERE customer_id = p_user;
  UPDATE public.profiles SET
    full_name = 'Deleted user', email = NULL, phone = NULL, gender = NULL,
    date_of_birth = NULL, avatar_url = NULL, is_active = false,
    leaderboard_opt_in = false, verification_status = 'unverified'
  WHERE id = p_user;
  RETURN jsonb_build_object('user_id', p_user, 'mode', 'anonymised');
END;
$$;

REVOKE ALL ON FUNCTION public.admin_erase_account(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_erase_account(uuid, text) TO authenticated;
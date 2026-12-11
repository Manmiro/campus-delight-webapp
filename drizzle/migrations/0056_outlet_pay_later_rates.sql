ALTER TABLE public.outlets
 ADD COLUMN loan_rate_7d_pct integer NOT NULL DEFAULT 15 CHECK (loan_rate_7d_pct BETWEEN 0 AND 100),
 ADD COLUMN loan_rate_14d_pct integer NOT NULL DEFAULT 25 CHECK (loan_rate_14d_pct BETWEEN 0 AND 100),
 ADD COLUMN loan_rate_30d_pct integer NOT NULL DEFAULT 50 CHECK (loan_rate_30d_pct BETWEEN 0 AND 100);
GRANT SELECT (loan_rate_7d_pct,loan_rate_14d_pct,loan_rate_30d_pct) ON public.outlets TO authenticated;
GRANT ALL ON public.outlets TO service_role;

-- Guard direct SQL/Data API updates as well as the audited HQ RPC.
CREATE OR REPLACE FUNCTION public.guard_outlet_loan_rates() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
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
END; $$;
CREATE TRIGGER guard_outlet_loan_rates BEFORE UPDATE ON public.outlets FOR EACH ROW EXECUTE FUNCTION public.guard_outlet_loan_rates();
REVOKE ALL ON FUNCTION public.guard_outlet_loan_rates() FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.admin_update_outlet_details(p_outlet_id uuid,p_patch jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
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
END; $$;
REVOKE ALL ON FUNCTION public.admin_update_outlet_details(uuid,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_update_outlet_details(uuid,jsonb) TO authenticated;

-- Preserve every existing checkout/overdue/ledger safeguard, replacing only rate lookup.
DO $$
DECLARE v_definition text; v_updated text;
BEGIN
 IF to_regprocedure('public.place_order_with_fulfillment(jsonb,text,text,text,bigint,uuid,integer,bigint)') IS NOT NULL THEN
  SELECT pg_get_functiondef('public.place_order_with_fulfillment(jsonb,text,text,text,bigint,uuid,integer,bigint)'::regprocedure) INTO v_definition;
 ELSIF to_regprocedure('public.place_order_with_fulfillment(jsonb,text,text,text,bigint,uuid,integer)') IS NOT NULL THEN
  SELECT pg_get_functiondef('public.place_order_with_fulfillment(jsonb,text,text,text,bigint,uuid,integer)'::regprocedure) INTO v_definition;
 ELSE
  RAISE EXCEPTION 'Checkout function is missing';
 END IF;
 v_updated:=replace(v_definition,'v_charge_pct:=CASE p_loan_term_days WHEN 7 THEN 15 WHEN 14 THEN 25 ELSE 50 END;',
 'SELECT CASE p_loan_term_days WHEN 7 THEN loan_rate_7d_pct WHEN 14 THEN loan_rate_14d_pct ELSE loan_rate_30d_pct END INTO v_charge_pct FROM public.outlets WHERE id=v_outlet FOR SHARE;');
 IF v_updated=v_definition THEN RAISE EXCEPTION 'Checkout rate lookup was not updated'; END IF;
 EXECUTE v_updated;
END; $$;

CREATE OR REPLACE FUNCTION public.place_order_with_rate_quote(
 p_items jsonb,p_payment_method text,p_fulfillment_method text,p_delivery_address text DEFAULT NULL,
 p_expected_fee_kobo bigint DEFAULT NULL,p_subscription_id uuid DEFAULT NULL,p_loan_term_days integer DEFAULT NULL,
 p_expected_meal_cap_kobo bigint DEFAULT NULL,p_expected_loan_rate_pct integer DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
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
END; $$;
REVOKE ALL ON FUNCTION public.place_order_with_rate_quote(jsonb,text,text,text,bigint,uuid,integer,bigint,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.place_order_with_rate_quote(jsonb,text,text,text,bigint,uuid,integer,bigint,integer) TO authenticated;
NOTIFY pgrst,'reload schema';

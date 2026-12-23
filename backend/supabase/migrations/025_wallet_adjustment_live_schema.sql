-- Production uses wallets and transactions. Record the correction and audit
-- together with the balance change, under the wallet row lock.
CREATE OR REPLACE FUNCTION public.safipay_adjust_customer_wallet(
 p_user uuid,p_wallet uuid,p_direction text,p_amount numeric,
 p_reason text,p_admin uuid,p_key uuid
) RETURNS jsonb
LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE
 k text := 'admin_adjust_' || p_key;
 prior public.transactions%ROWTYPE;
 bal numeric; next_bal numeric; tid uuid := gen_random_uuid(); details jsonb;
BEGIN
 IF p_user IS NULL OR p_wallet IS NULL OR p_admin IS NULL OR p_key IS NULL
 OR p_direction IS NULL OR p_direction NOT IN ('CREDIT','DEBIT')
 OR p_amount IS NULL OR p_amount <= 0 OR p_amount > 10000 OR p_amount <> round(p_amount,2)
 OR length(trim(coalesce(p_reason,''))) < 5 OR length(p_reason)>500 THEN
  RAISE EXCEPTION 'Invalid adjustment';
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(k,0));
 SELECT * INTO prior FROM public.transactions WHERE idempotency_key=k;
 IF FOUND THEN
  IF prior.user_id IS DISTINCT FROM p_user OR prior.metadata->>'wallet' IS DISTINCT FROM p_wallet::text
    OR prior.metadata->>'admin' IS DISTINCT FROM p_admin::text
    OR prior.metadata->>'direction' IS DISTINCT FROM p_direction
    OR prior.source_amount IS DISTINCT FROM p_amount
    OR prior.metadata->>'reason' IS DISTINCT FROM p_reason THEN RAISE EXCEPTION 'Adjustment details changed'; END IF;
  RETURN jsonb_build_object('id',prior.id,'availableBalance',prior.metadata->'newBalance');
 END IF;
 SELECT available_balance INTO bal FROM public.wallets
 WHERE id=p_wallet AND user_id=p_user AND currency_code='USD' FOR UPDATE;
 IF NOT FOUND OR bal IS NULL THEN RAISE EXCEPTION 'USD wallet not found'; END IF;
 IF p_direction='DEBIT' AND bal<p_amount THEN RAISE EXCEPTION 'Insufficient balance'; END IF;
 next_bal := bal + CASE WHEN p_direction='CREDIT' THEN p_amount ELSE -p_amount END;
 UPDATE public.wallets SET available_balance=next_bal,updated_at=now() WHERE id=p_wallet;
 details := jsonb_build_object('wallet',p_wallet,'admin',p_admin,'direction',p_direction,
  'reason',p_reason,'previousBalance',bal,'newBalance',next_bal);
 INSERT INTO public.transactions(id,idempotency_key,user_id,transaction_type,status,
 source_wallet_id,destination_wallet_id,source_amount,source_currency,destination_amount,
 destination_currency,fee_amount,title,metadata,completed_at)
 VALUES(tid,k,p_user,'SYSTEM_ADJUSTMENT','COMPLETED',
 CASE WHEN p_direction='DEBIT' THEN p_wallet END,
 CASE WHEN p_direction='CREDIT' THEN p_wallet END,p_amount,'USD',p_amount,'USD',0,
 'Admin balance adjustment',details,now());
 INSERT INTO public.audit_logs(user_id,action,resource_type,resource_id,actor_role,details)
 VALUES(p_user,'WALLET_'||p_direction,'wallets',p_wallet::text,'SUPER_ADMIN',details || jsonb_build_object('transaction',tid));
 RETURN jsonb_build_object('id',tid,'availableBalance',next_bal);
END $$;
REVOKE ALL ON FUNCTION public.safipay_adjust_customer_wallet(uuid,uuid,text,numeric,text,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.safipay_adjust_customer_wallet(uuid,uuid,text,numeric,text,uuid,uuid) TO service_role;
DO $$ BEGIN
 IF to_regprocedure('public.safipay_admin_adjust_usd(uuid,uuid,text,numeric,text,uuid,uuid)') IS NOT NULL THEN
  REVOKE ALL ON FUNCTION public.safipay_admin_adjust_usd(uuid,uuid,text,numeric,text,uuid,uuid) FROM service_role;
 END IF;
END $$;

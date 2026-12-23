-- Preserve the existing category check while allowing administrative corrections.
DO $$
DECLARE expr text;
BEGIN
 SELECT pg_get_expr(conbin,conrelid) INTO expr FROM pg_constraint
 WHERE conrelid='public.ledger_entries'::regclass AND conname='ledger_entries_category_check';
 IF expr IS NOT NULL THEN
  ALTER TABLE public.ledger_entries DROP CONSTRAINT ledger_entries_category_check;
  EXECUTE 'ALTER TABLE public.ledger_entries ADD CONSTRAINT ledger_entries_category_check CHECK (('
    || expr || ') OR category = ''ADMIN_ADJUSTMENT'')';
 END IF;
END $$;
CREATE OR REPLACE FUNCTION public.safipay_admin_adjust_usd(
 p_user uuid, p_wallet uuid, p_direction text, p_amount numeric,
 p_reason text, p_admin uuid, p_key uuid
) RETURNS jsonb
LANGUAGE plpgsql SECURITY INVOKER SET search_path = public, pg_temp AS $$
DECLARE
 k text := 'admin_adjust_' || p_key;
 prev public.ledger_entries%ROWTYPE;
 bal numeric;
 gid uuid := gen_random_uuid();
 result jsonb;
BEGIN
 IF p_user IS NULL OR p_wallet IS NULL OR p_admin IS NULL OR p_key IS NULL
 OR p_direction NOT IN ('CREDIT','DEBIT') OR p_direction IS NULL
 OR p_amount IS NULL OR p_amount <= 0 OR p_amount > 10000
 OR p_amount <> round(p_amount,2) OR length(trim(coalesce(p_reason,''))) < 5
 OR length(p_reason)>500 THEN RAISE EXCEPTION 'Invalid adjustment'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(k,0));
 SELECT * INTO prev FROM public.ledger_entries WHERE idempotency_key=k;
 IF FOUND THEN
  IF prev.account_owner_id IS DISTINCT FROM p_user OR prev.amount IS DISTINCT FROM p_amount
   OR prev.entry_type::text IS DISTINCT FROM p_direction
   OR prev.metadata->>'wallet' IS DISTINCT FROM p_wallet::text
   OR prev.metadata->>'admin' IS DISTINCT FROM p_admin::text
   OR prev.metadata->>'reason' IS DISTINCT FROM p_reason THEN
   RAISE EXCEPTION 'Adjustment details changed';
  END IF;
  RETURN prev.metadata->'receipt';
 END IF;
 SELECT available_balance INTO bal FROM public.user_wallets
 WHERE id=p_wallet AND user_id=p_user AND currency='USD' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'USD wallet not found'; END IF;
 IF p_direction='DEBIT' AND bal < p_amount THEN RAISE EXCEPTION 'Insufficient balance'; END IF;
 UPDATE public.user_wallets SET available_balance=available_balance+
 CASE WHEN p_direction='CREDIT' THEN p_amount ELSE -p_amount END, updated_at=now()
 WHERE id=p_wallet RETURNING available_balance INTO bal;
 result := jsonb_build_object('id',gid,'availableBalance',bal);
 INSERT INTO public.ledger_entries(tx_group_id,account_owner_id,account_code,entry_type,
 amount,balance_after,category,idempotency_key,metadata)
 VALUES(gid,p_user,'USER_WALLET',p_direction,p_amount,bal,'ADMIN_ADJUSTMENT',k,
 jsonb_build_object('wallet',p_wallet,'admin',p_admin,'reason',p_reason,'receipt',result));
 RETURN result;
END;
$$;
REVOKE ALL ON FUNCTION public.safipay_admin_adjust_usd(uuid,uuid,text,numeric,text,uuid,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.safipay_admin_adjust_usd(uuid,uuid,text,numeric,text,uuid,uuid) TO service_role;

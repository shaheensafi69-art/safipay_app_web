-- Only a trusted backend that already verified settlement can post a deposit.
CREATE OR REPLACE FUNCTION public.post_confirmed_crypto_deposit(
 p_user uuid, p_hash text, p_network text, p_token text, p_amount numeric
) RETURNS jsonb
LANGUAGE plpgsql SECURITY INVOKER SET search_path=public,pg_temp AS $$
DECLARE
 hash text := lower(trim(p_hash));
 idem text := 'crypto_dep_' || hash;
 previous public.ledger_entries%ROWTYPE;
 rate numeric;
 fee numeric;
 net numeric;
 balance numeric;
 gid uuid := gen_random_uuid();
 result jsonb;
BEGIN
 IF p_user IS NULL OR hash IS NULL OR hash !~ '^(0x)?[0-9a-f]{64}$'
    OR p_network IS NULL OR p_network NOT IN ('TRC20','POLYGON','ERC20','BEP20')
    OR p_token IS NULL OR p_token NOT IN ('USDT','USDC')
    OR p_amount IS NULL OR p_amount<=0 OR p_amount>=1e14 OR p_amount<>round(p_amount,4)
 THEN RAISE EXCEPTION 'Invalid deposit'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(regexp_replace(hash,'^0x',''),0));
 SELECT * INTO previous FROM public.ledger_entries
 WHERE lower(idempotency_key) IN ('crypto_dep_'||regexp_replace(hash,'^0x',''),
                                  'crypto_dep_0x'||regexp_replace(hash,'^0x','')) LIMIT 1;
 IF FOUND THEN
   IF previous.account_owner_id IS DISTINCT FROM p_user OR
      previous.metadata->>'token' IS DISTINCT FROM p_token OR
      previous.metadata->>'network' IS DISTINCT FROM p_network OR
      (previous.metadata->>'gross_amount')::numeric IS DISTINCT FROM p_amount
   THEN RAISE EXCEPTION 'Conflicting deposit'; END IF;
   RETURN jsonb_build_object('success',true,'duplicate',true,'transactionId',previous.tx_group_id);
 END IF;
 SELECT crypto_topup_fee_percent INTO STRICT rate FROM public.platform_settings WHERE id=1;
 IF rate IS NULL OR rate<0 OR rate>=100 THEN RAISE EXCEPTION 'Invalid fee'; END IF;
 fee:=round(p_amount*rate/100,4);
 net:=p_amount-fee;
 IF net<=0 THEN RAISE EXCEPTION 'Deposit too small'; END IF;
 UPDATE public.user_wallets SET available_balance=available_balance+net, updated_at=now()
 WHERE user_id=p_user AND currency='USD' RETURNING available_balance INTO balance;
 IF NOT FOUND THEN RAISE EXCEPTION 'Missing wallet'; END IF;
 INSERT INTO public.ledger_entries(tx_group_id,account_owner_id,account_code,entry_type,amount,
   balance_after,category,idempotency_key,metadata) VALUES
  (gid,NULL,'CRYPTO_CLEARING','DEBIT',p_amount,NULL,'CRYPTO_DEPOSIT','crypto_src_'||hash,
    jsonb_build_object('tx_hash',hash)),
  (gid,p_user,'USER_WALLET','CREDIT',net,balance,'CRYPTO_DEPOSIT',idem,
    jsonb_build_object('tx_hash',hash,'network',p_network,'token',p_token,'gross_amount',p_amount,'fee_amount',fee));
 IF fee>0 THEN
   INSERT INTO public.ledger_entries(tx_group_id,account_code,entry_type,amount,category,idempotency_key,metadata)
    VALUES(gid,'REVENUE_TOPUP_FEES','CREDIT',fee,'CRYPTO_DEPOSIT','crypto_fee_'||hash,
           jsonb_build_object('tx_hash',hash));
 END IF;
 RETURN jsonb_build_object('success',true,'transactionId',gid,'grossAmount',p_amount,
     'feeAmount',fee,'netCredit',net,'newBalance',balance);
END;
$$;
REVOKE ALL ON FUNCTION public.post_confirmed_crypto_deposit(uuid,text,text,text,numeric) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.post_confirmed_crypto_deposit(uuid,text,text,text,numeric) TO service_role;

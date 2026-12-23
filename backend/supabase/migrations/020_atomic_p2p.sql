-- Some installations already have payment_requests. Leave their existing
-- grants and policies untouched. Bootstrap a restricted table on fresh installs.
DO $bootstrap$
BEGIN
 IF to_regclass('public.payment_requests') IS NULL THEN
  CREATE TABLE public.payment_requests (
   id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
   requester_id uuid NOT NULL REFERENCES auth.users(id),
   payer_id uuid NOT NULL REFERENCES auth.users(id),
   payer_safi_tag text NOT NULL, payer_email text,
   amount numeric(18,2) NOT NULL CHECK(amount > 0),
   currency text NOT NULL DEFAULT 'USD' CHECK(currency='USD'),
   note text, status text NOT NULL DEFAULT 'PENDING'
     CHECK(status IN ('PENDING','PAID','DECLINED','CANCELLED')),
   created_at timestamptz NOT NULL DEFAULT now(),
   updated_at timestamptz NOT NULL DEFAULT now(),
   CHECK(requester_id <> payer_id)
  );
  CREATE INDEX ON public.payment_requests(payer_id,created_at DESC);
  CREATE INDEX ON public.payment_requests(requester_id,created_at DESC);
  ALTER TABLE public.payment_requests ENABLE ROW LEVEL SECURITY;
  REVOKE ALL ON public.payment_requests FROM anon, authenticated, PUBLIC;
  GRANT SELECT, INSERT, UPDATE(status,updated_at) ON public.payment_requests TO authenticated;
  GRANT SELECT, UPDATE ON public.payment_requests TO service_role;
  CREATE POLICY participants_read ON public.payment_requests FOR SELECT TO authenticated
    USING (auth.uid() IN (requester_id,payer_id));
  CREATE POLICY requester_create ON public.payment_requests FOR INSERT TO authenticated
    WITH CHECK (requester_id=auth.uid() AND status='PENDING');
  CREATE POLICY participant_close ON public.payment_requests FOR UPDATE TO authenticated
    USING (status='PENDING' AND auth.uid() IN (requester_id,payer_id))
    WITH CHECK ((requester_id=auth.uid() AND status='CANCELLED')
                OR (payer_id=auth.uid() AND status='DECLINED'));
 END IF;
END $bootstrap$;

CREATE OR REPLACE FUNCTION public.safipay_requester(p_request uuid)
RETURNS TABLE(safipay_tag text, full_name text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
 SELECT u.safipay_tag::text,u.full_name FROM public.payment_requests r
 JOIN public.users_profile u ON u.id=r.requester_id
 WHERE r.id=p_request AND r.payer_id=auth.uid() AND r.status='PENDING'
$$;
REVOKE ALL ON FUNCTION public.safipay_requester(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.safipay_requester(uuid) TO authenticated;

-- Deploy before the p2p-transfer function. Only that authenticated service
-- supplies p_sender. Both balances, ledger legs and request settle together.
CREATE OR REPLACE FUNCTION public.safipay_transfer_usd(
  p_sender uuid, p_identifier text, p_amount numeric, p_note text,
  p_key uuid, p_expected uuid DEFAULT NULL, p_request uuid DEFAULT NULL
) RETURNS jsonb
LANGUAGE plpgsql SECURITY INVOKER SET search_path = public, pg_temp AS $$
DECLARE
  recipient public.users_profile%ROWTYPE;
  previous public.ledger_entries%ROWTYPE;
  clean text := regexp_replace(trim(p_identifier), '^@', '');
  debit_key text := 'p2p_send_' || p_sender || '_' || p_key;
  gid uuid := gen_random_uuid();
  remaining numeric;
  credited numeric;
  result jsonb;
BEGIN
  IF p_sender IS NULL OR p_key IS NULL OR coalesce(clean,'') = ''
     OR p_amount IS NULL OR p_amount <= 0 OR p_amount >= 1e14
     OR p_amount <> round(p_amount,2) THEN
    RAISE EXCEPTION 'Invalid transfer details';
  END IF;
  -- Serialize retries even before the first transaction inserts its ledger row.
  PERFORM pg_advisory_xact_lock(hashtextextended(debit_key, 0));
  SELECT * INTO previous FROM public.ledger_entries WHERE idempotency_key = debit_key;
  IF FOUND THEN
    IF previous.amount <> p_amount OR previous.metadata->>'identifier' IS DISTINCT FROM clean
       OR previous.metadata->>'note' IS DISTINCT FROM p_note
       OR previous.metadata->>'expected' IS DISTINCT FROM p_expected::text
       OR previous.metadata->>'request' IS DISTINCT FROM p_request::text THEN
      RAISE EXCEPTION 'Transfer details changed';
    END IF;
    RETURN previous.metadata->'receipt';
  END IF;

  BEGIN
    SELECT * INTO STRICT recipient FROM public.users_profile
      WHERE lower(regexp_replace(safipay_tag, '^@', '')) = lower(clean)
         OR lower(email) = lower(clean) OR phone = clean;
  EXCEPTION WHEN no_data_found OR too_many_rows THEN
    RAISE EXCEPTION 'Verify the recipient again';
  END;
  IF recipient.id = p_sender OR (p_expected IS NOT NULL AND recipient.id <> p_expected) THEN
    RAISE EXCEPTION 'Verify the recipient again';
  END IF;
  PERFORM 1 FROM public.users_profile WHERE id IN (p_sender,recipient.id) ORDER BY id FOR SHARE;
  IF EXISTS (SELECT 1 FROM public.users_profile WHERE id IN (p_sender,recipient.id) AND is_account_frozen)
     OR public.account_is_restricted(p_sender) IS NOT FALSE
     OR public.account_is_restricted(recipient.id) IS NOT FALSE THEN
    RAISE EXCEPTION 'Account is restricted';
  END IF;

  IF p_request IS NOT NULL THEN
    UPDATE public.payment_requests SET status='PAID', updated_at=now()
      WHERE id=p_request AND payer_id=p_sender AND requester_id=recipient.id
        AND amount=p_amount AND currency='USD' AND status='PENDING';
    IF NOT FOUND THEN RAISE EXCEPTION 'Payment request is no longer pending'; END IF;
  END IF;
  PERFORM 1 FROM public.user_wallets WHERE user_id IN (p_sender,recipient.id)
    ORDER BY user_id FOR UPDATE;
  UPDATE public.user_wallets SET available_balance=available_balance-p_amount,updated_at=now()
    WHERE user_id=p_sender AND currency='USD' AND available_balance>=p_amount
    RETURNING available_balance INTO remaining;
  IF NOT FOUND THEN RAISE EXCEPTION 'Insufficient balance or unavailable wallet'; END IF;
  UPDATE public.user_wallets SET available_balance=available_balance+p_amount,updated_at=now()
    WHERE user_id=recipient.id AND currency='USD' RETURNING available_balance INTO credited;
  IF NOT FOUND THEN RAISE EXCEPTION 'Recipient wallet unavailable'; END IF;

  result := jsonb_build_object('success',true,'transactionId',gid,'senderNewBalance',remaining,
    'recipientTag',recipient.safipay_tag,'recipientName',recipient.full_name,
    'message','Transfer successful');
  INSERT INTO public.ledger_entries(tx_group_id,account_owner_id,account_code,entry_type,
    amount,balance_after,category,idempotency_key,metadata) VALUES
    (gid,p_sender,'USER_WALLET','DEBIT',p_amount,remaining,'P2P_SEND',debit_key,
     jsonb_build_object('recipient_tag',recipient.safipay_tag,'recipient_name',recipient.full_name,
       'note',p_note,'identifier',clean,'expected',p_expected,'request',p_request,'receipt',result)),
    (gid,recipient.id,'USER_WALLET','CREDIT',p_amount,credited,'P2P_RECEIVE',
     'p2p_rec_' || gid,jsonb_build_object('sender_id',p_sender,'note',p_note,'request',p_request));
  RETURN result;
END;
$$;
REVOKE ALL ON FUNCTION public.safipay_transfer_usd(uuid,text,numeric,text,uuid,uuid,uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.safipay_transfer_usd(uuid,text,numeric,text,uuid,uuid,uuid) TO service_role;

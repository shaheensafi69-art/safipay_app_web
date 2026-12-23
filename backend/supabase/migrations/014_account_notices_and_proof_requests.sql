-- Account restrictions, transaction evidence and durable email delivery.
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS restriction_instructions text;
CREATE TABLE IF NOT EXISTS public.account_proof_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  transaction_reference text NOT NULL,
  instructions text NOT NULL,
  status text NOT NULL DEFAULT 'REQUESTED' CHECK (status IN ('REQUESTED','SUBMITTED','APPROVED','REJECTED')),
  object_key text,
  created_at timestamptz NOT NULL DEFAULT now(),
  submitted_at timestamptz,
  reviewed_at timestamptz
);
ALTER TABLE public.account_proof_requests ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.account_proof_requests FROM anon, authenticated;
GRANT SELECT ON public.account_proof_requests TO authenticated;
GRANT ALL ON public.account_proof_requests TO service_role;
DROP POLICY IF EXISTS own_proof_requests ON public.account_proof_requests;
CREATE POLICY own_proof_requests ON public.account_proof_requests FOR SELECT TO authenticated
  USING (user_id = auth.uid());

CREATE TABLE IF NOT EXISTS public.customer_email_outbox (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  event_key text UNIQUE NOT NULL,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  event_type text NOT NULL,
  payload jsonb NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now(),
  available_at timestamptz NOT NULL DEFAULT now(),
  attempts integer NOT NULL DEFAULT 0,
  lease_until timestamptz,
  sent_at timestamptz,
  last_error text
);
ALTER TABLE public.customer_email_outbox ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.customer_email_outbox FROM anon, authenticated;
GRANT ALL ON public.customer_email_outbox TO service_role;
CREATE INDEX IF NOT EXISTS customer_email_outbox_ready ON public.customer_email_outbox(available_at)
  WHERE sent_at IS NULL;

CREATE OR REPLACE FUNCTION public.enqueue_customer_email(p_key text, p_user uuid, p_type text, p_payload jsonb)
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = public, pg_temp AS $$
  INSERT INTO public.customer_email_outbox(event_key,user_id,event_type,payload)
  SELECT p_key,p_user,p_type,coalesce(p_payload,'{}'::jsonb) WHERE p_user IS NOT NULL
  ON CONFLICT(event_key) DO NOTHING;
$$;
REVOKE ALL ON FUNCTION public.enqueue_customer_email(text,uuid,text,jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.account_is_restricted(p_user uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public, pg_temp AS $$
  SELECT coalesce((SELECT is_blacklisted FROM public.profiles WHERE id=p_user),false);
$$;
REVOKE ALL ON FUNCTION public.account_is_restricted(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.account_is_restricted(uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.admin_set_account_restriction(p_user uuid, p_frozen boolean, p_reason text, p_instructions text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE was_frozen boolean;
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Forbidden'; END IF;
  PERFORM 1 FROM public.profiles WHERE id=p_user FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Account not found'; END IF;
  was_frozen := public.account_is_restricted(p_user);
  IF p_frozen AND (nullif(trim(p_reason),'') IS NULL OR nullif(trim(p_instructions),'') IS NULL) THEN
    RAISE EXCEPTION 'Reason and customer instructions are required';
  END IF;
  UPDATE public.profiles SET is_blacklisted=p_frozen, blacklist_reason=CASE WHEN p_frozen THEN trim(p_reason) END,
    restriction_instructions=CASE WHEN p_frozen THEN trim(p_instructions) END, updated_at=now() WHERE id=p_user;
  IF was_frozen IS DISTINCT FROM p_frozen THEN
    PERFORM public.enqueue_customer_email('restriction:'||gen_random_uuid(),p_user,
      CASE WHEN p_frozen THEN 'ACCOUNT_FROZEN' ELSE 'ACCOUNT_REOPENED' END,
      jsonb_build_object('reason',p_reason,'instructions',p_instructions));
  END IF;
END $$;
REVOKE ALL ON FUNCTION public.admin_set_account_restriction(uuid,boolean,text,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_account_restriction(uuid,boolean,text,text) TO service_role;

CREATE OR REPLACE FUNCTION public.proof_request_notice() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  PERFORM public.enqueue_customer_email('proof:'||NEW.id,NEW.user_id,'PROOF_REQUEST',
    jsonb_build_object('reference',NEW.transaction_reference,'instructions',NEW.instructions));
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS proof_request_notice ON public.account_proof_requests;
CREATE TRIGGER proof_request_notice AFTER INSERT ON public.account_proof_requests
  FOR EACH ROW EXECUTE FUNCTION public.proof_request_notice();

CREATE OR REPLACE FUNCTION public.submit_account_proof(p_request uuid, p_key text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF auth.uid() IS NULL OR p_key NOT LIKE 'transaction-proofs/'||auth.uid()||'/'||p_request||'/%' THEN
    RAISE EXCEPTION 'Invalid proof';
  END IF;
  UPDATE public.account_proof_requests SET object_key=p_key,status='SUBMITTED',submitted_at=now()
    WHERE id=p_request AND user_id=auth.uid() AND status='REQUESTED';
  IF NOT FOUND THEN RAISE EXCEPTION 'Request is no longer available'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.submit_account_proof(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_account_proof(uuid,text) TO authenticated;

-- Reject new outgoing operations for restricted accounts, including service role calls.
CREATE OR REPLACE FUNCTION public.guard_restricted_outgoing() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE j jsonb := to_jsonb(NEW); uid uuid; recipient uuid;
BEGIN
  IF TG_TABLE_NAME IN ('internal_transfers','wallet_internal_transfers') THEN
    uid := coalesce(j->>'sender_id',j->>'sender_user_id')::uuid;
    recipient := coalesce(j->>'recipient_id',j->>'recipient_user_id')::uuid;
    IF public.account_is_restricted(recipient) THEN RAISE EXCEPTION 'Recipient account is restricted'; END IF;
  ELSE
    IF TG_TABLE_NAME='visa_direct_transactions' AND j->>'direction'='INBOUND' THEN RETURN NEW; END IF;
    uid := (j->>'user_id')::uuid;
  END IF;
  IF public.account_is_restricted(uid) THEN RAISE EXCEPTION 'Account is restricted'; END IF;
  RETURN NEW;
END $$;
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['internal_transfers','wallet_internal_transfers','crypto_withdrawals','wallet_withdrawals','visa_direct_transactions','card_topup_operations'] LOOP
    IF to_regclass('public.'||t) IS NOT NULL THEN
      EXECUTE format('DROP TRIGGER IF EXISTS guard_restricted_outgoing ON public.%I',t);
      EXECUTE format('CREATE TRIGGER guard_restricted_outgoing BEFORE INSERT ON public.%I FOR EACH ROW EXECUTE FUNCTION public.guard_restricted_outgoing()',t);
    END IF;
  END LOOP;
END $$;

-- Financial notices are emitted only on recorded final states.
CREATE OR REPLACE FUNCTION public.financial_email_notice() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE j jsonb := to_jsonb(NEW); oldj jsonb := '{}'::jsonb; typ text; uid uuid; payload jsonb; current_status text; previous_status text;
BEGIN
  IF TG_OP='UPDATE' THEN oldj := to_jsonb(OLD); END IF;
  IF TG_TABLE_NAME='ledger_entries' AND TG_OP='INSERT' THEN
    IF coalesce(j->>'category','') NOT IN ('P2P_SEND','P2P_RECEIVE') THEN RETURN NEW; END IF;
    uid := (j->>'account_owner_id')::uuid;
    payload := jsonb_build_object('reference',coalesce(j->>'tx_group_id',j->>'id'),
      'status','COMPLETED','amount',j->>'amount','asset','USD',
      'direction',CASE WHEN j->>'category'='P2P_SEND' THEN 'SENT' ELSE 'RECEIVED' END);
    PERFORM public.enqueue_customer_email('ledger-transfer:'||(j->>'id'),uid,'TRANSFER',payload);
    RETURN NEW;
  END IF;
  current_status := coalesce(j->>'status',j->>'operation_status');
  previous_status := coalesce(oldj->>'status',oldj->>'operation_status');
  IF current_status IS NOT DISTINCT FROM previous_status THEN RETURN NEW; END IF;
  IF TG_TABLE_NAME='wallet_deposits' AND current_status='CREDITED' THEN typ:='DEPOSIT';
  ELSIF TG_TABLE_NAME='deposits' AND current_status='COMPLETED' THEN typ:='DEPOSIT';
  ELSIF TG_TABLE_NAME IN ('wallet_withdrawals','crypto_withdrawals') AND current_status IN ('COMPLETED','FAILED','REJECTED','CANCELLED','REFUNDED') THEN typ:='WITHDRAWAL';
  ELSIF TG_TABLE_NAME IN ('internal_transfers','wallet_internal_transfers') AND current_status='COMPLETED' THEN typ:='TRANSFER';
  ELSIF TG_TABLE_NAME IN ('visa_direct_transactions','card_transactions') AND current_status IN ('COMPLETED','DECLINED','FAILED','REVERSED') THEN typ:='PAYMENT';
  ELSIF TG_TABLE_NAME='card_topup_operations' AND current_status IN ('CONFIRMED','REVERSED','FAILED') THEN typ:='PAYMENT';
  ELSE RETURN NEW; END IF;
  payload := jsonb_build_object('reference',coalesce(j->>'reference_code',j->>'tx_hash',j->>'id'),
    'status',current_status,'amount',coalesce(j->>'amount',j->>'requested_amount',j->>'gross_amount',j->>'gross_amount_usd',j->>'billing_amount_usd',j->>'amount_requested_usd'),
    'asset',coalesce(j->>'asset_symbol',j->>'asset_code',j->>'currency','USD'));
  IF typ='TRANSFER' THEN
    uid := coalesce(j->>'sender_id',j->>'sender_user_id')::uuid;
    PERFORM public.enqueue_customer_email(TG_TABLE_NAME||':'||(j->>'id')||':'||(j->>'status')||':sender',uid,typ,payload||'{"direction":"SENT"}'::jsonb);
    uid := coalesce(j->>'recipient_id',j->>'recipient_user_id')::uuid;
    PERFORM public.enqueue_customer_email(TG_TABLE_NAME||':'||(j->>'id')||':'||(j->>'status')||':recipient',uid,typ,payload||'{"direction":"RECEIVED"}'::jsonb);
  ELSE
    uid := (j->>'user_id')::uuid;
    PERFORM public.enqueue_customer_email(TG_TABLE_NAME||':'||(j->>'id')||':'||(j->>'status'),uid,typ,payload);
  END IF;
  RETURN NEW;
END $$;
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['wallet_deposits','deposits','wallet_withdrawals','crypto_withdrawals','internal_transfers','wallet_internal_transfers','visa_direct_transactions','card_transactions','card_topup_operations','ledger_entries'] LOOP
    IF to_regclass('public.'||t) IS NOT NULL THEN
      EXECUTE format('DROP TRIGGER IF EXISTS financial_email_notice ON public.%I',t);
      EXECUTE format('CREATE TRIGGER financial_email_notice AFTER INSERT OR UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.financial_email_notice()',t);
    END IF;
  END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.session_email_notice() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  PERFORM public.enqueue_customer_email('session:'||NEW.id,NEW.user_id,'LOGIN',
    jsonb_build_object('time',NEW.created_at));
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS safipay_session_email_notice ON auth.sessions;
CREATE TRIGGER safipay_session_email_notice AFTER INSERT ON auth.sessions
  FOR EACH ROW EXECUTE FUNCTION public.session_email_notice();

CREATE OR REPLACE FUNCTION public.claim_customer_emails(p_limit integer DEFAULT 25)
RETURNS TABLE(id uuid, event_type text, payload jsonb, email text, full_name text, attempts integer)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Forbidden'; END IF;
  RETURN QUERY WITH picked AS (
    SELECT o.id FROM public.customer_email_outbox o WHERE o.sent_at IS NULL
      AND o.available_at<=now() AND (o.lease_until IS NULL OR o.lease_until<now())
    ORDER BY o.created_at FOR UPDATE SKIP LOCKED LIMIT greatest(1,least(p_limit,100))
  ), claimed AS (
    UPDATE public.customer_email_outbox o SET lease_until=now()+interval '5 minutes',attempts=o.attempts+1
    FROM picked WHERE o.id=picked.id RETURNING o.*
  )
  SELECT c.id,c.event_type,c.payload,u.email::text,
    coalesce(nullif(trim(concat_ws(' ',p.first_name,p.last_name)),''),'Customer')::text,c.attempts
  FROM claimed c JOIN auth.users u ON u.id=c.user_id LEFT JOIN public.profiles p ON p.id=c.user_id;
END $$;
REVOKE ALL ON FUNCTION public.claim_customer_emails(integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_customer_emails(integer) TO service_role;

CREATE TABLE IF NOT EXISTS public.account_restriction_card_locks (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  card_id uuid NOT NULL,
  PRIMARY KEY(user_id,card_id)
);
ALTER TABLE public.account_restriction_card_locks ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.account_restriction_card_locks FROM anon, authenticated;
GRANT ALL ON public.account_restriction_card_locks TO service_role;

CREATE OR REPLACE FUNCTION public.protect_account_restriction_fields() RETURNS trigger
LANGUAGE plpgsql SET search_path = public, pg_temp AS $$
BEGIN
  IF auth.role() IN ('authenticated','anon') THEN
    IF TG_TABLE_NAME='profiles' AND (
      NEW.is_blacklisted IS DISTINCT FROM OLD.is_blacklisted OR
      NEW.blacklist_reason IS DISTINCT FROM OLD.blacklist_reason OR
      NEW.restriction_instructions IS DISTINCT FROM OLD.restriction_instructions
    ) THEN RAISE EXCEPTION 'Account restrictions can only be changed by SafiPay support'; END IF;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS protect_account_restriction_fields ON public.profiles;
CREATE TRIGGER protect_account_restriction_fields BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_account_restriction_fields();

-- Durable push delivery and notification-center rows for account events.
ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS source_event_key text;
ALTER TABLE public.notifications
  ADD COLUMN IF NOT EXISTS category text,
  ADD COLUMN IF NOT EXISTS description text,
  ADD COLUMN IF NOT EXISTS route text,
  ADD COLUMN IF NOT EXISTS body text;
UPDATE public.notifications SET
  category=coalesce(category,type,'IMPORTANT_NOTICES'),
  description=coalesce(description,message,body,''),
  body=coalesce(body,message,description,'');
CREATE UNIQUE INDEX IF NOT EXISTS notifications_source_event_key_unique
  ON public.notifications(source_event_key) WHERE source_event_key IS NOT NULL;

CREATE TABLE IF NOT EXISTS public.user_push_devices (
  installation_id text PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  platform text NOT NULL CHECK (platform IN ('android','ios')),
  created_at timestamptz NOT NULL DEFAULT now(),
  last_seen_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS user_push_devices_by_user ON public.user_push_devices(user_id);
ALTER TABLE public.user_push_devices ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.user_push_devices FROM anon, authenticated;
GRANT ALL ON public.user_push_devices TO service_role;

CREATE OR REPLACE FUNCTION public.register_push_device(p_fid text, p_platform text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE uid uuid := auth.uid();
BEGIN
  -- The value stored here is an FCM registration token (not a Firebase
  -- Installation ID). FCM tokens can contain punctuation and exceed 128 chars.
  IF uid IS NULL OR length(p_fid) NOT BETWEEN 32 AND 4096 OR
     p_fid ~ '[[:space:]]' OR
     p_platform NOT IN ('android','ios') THEN
    RAISE EXCEPTION 'Invalid push device';
  END IF;
  DELETE FROM public.user_push_devices WHERE installation_id=p_fid AND user_id<>uid;
  IF (SELECT count(*) FROM public.user_push_devices WHERE user_id=uid AND installation_id<>p_fid) >= 4
     AND NOT EXISTS (SELECT 1 FROM public.user_push_devices WHERE user_id=uid AND installation_id=p_fid) THEN
    RAISE EXCEPTION 'A maximum of four devices can receive push notifications';
  END IF;
  INSERT INTO public.user_push_devices(installation_id,user_id,platform,last_seen_at)
    VALUES (p_fid,uid,p_platform,now())
  ON CONFLICT(installation_id) DO UPDATE SET user_id=excluded.user_id,
    platform=excluded.platform,last_seen_at=now();
END $$;
REVOKE ALL ON FUNCTION public.register_push_device(text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_push_device(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.unregister_push_device(p_fid text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  DELETE FROM public.user_push_devices WHERE installation_id=p_fid AND user_id=auth.uid();
END $$;
REVOKE ALL ON FUNCTION public.unregister_push_device(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.unregister_push_device(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.unregister_all_push_devices()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Not authenticated'; END IF;
  DELETE FROM public.user_push_devices WHERE user_id=auth.uid();
END $$;
REVOKE ALL ON FUNCTION public.unregister_all_push_devices() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.unregister_all_push_devices() TO authenticated;

CREATE TABLE IF NOT EXISTS public.customer_push_outbox (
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
ALTER TABLE public.customer_push_outbox ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.customer_push_outbox FROM anon, authenticated;
GRANT ALL ON public.customer_push_outbox TO service_role;
CREATE INDEX IF NOT EXISTS customer_push_outbox_ready
  ON public.customer_push_outbox(available_at) WHERE sent_at IS NULL;

CREATE OR REPLACE FUNCTION public.queue_customer_in_app_and_push(
  p_key text, p_user uuid, p_type text, p_payload jsonb
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE kind text := upper(coalesce(p_type,'')); payload jsonb := coalesce(p_payload,'{}'::jsonb);
  category_name text; title_text text; body_text text; destination text;
BEGIN
  IF p_user IS NULL THEN RETURN; END IF;
  category_name := CASE
    WHEN kind IN ('KYC_APPROVED','KYC_REJECTED','VERIFICATION') THEN 'VERIFICATION'
    WHEN kind IN ('ACCOUNT_FROZEN','ACCOUNT_REOPENED') THEN 'ACCOUNT'
    WHEN kind IN ('PROOF_REQUEST','SUPPORT_REPLY') THEN 'IMPORTANT_NOTICES'
    WHEN kind IN ('ADDRESS_APPEAL') THEN 'ACCOUNT'
    WHEN kind IN ('LOGIN','PASSWORD_CHANGED','EMAIL_CHANGED','PHONE_CHANGED','NEW_DEVICE','SECURITY') THEN 'SECURITY'
    WHEN kind IN ('TRANSFER') THEN 'TRANSFERS'
    WHEN kind IN ('PAYMENT','CARD') THEN 'CARD_ACTIVITY'
    WHEN kind IN ('DEPOSIT','WITHDRAWAL') THEN 'DEPOSITS'
    ELSE 'IMPORTANT_NOTICES' END;
  title_text := CASE kind
    WHEN 'ACCOUNT_FROZEN' THEN 'Account temporarily frozen'
    WHEN 'ACCOUNT_REOPENED' THEN 'Account access restored'
    WHEN 'PROOF_REQUEST' THEN 'Documents requested for a transaction'
    WHEN 'KYC_APPROVED' THEN 'Identity verification approved'
    WHEN 'KYC_REJECTED' THEN 'Identity verification needs attention'
    WHEN 'LOGIN' THEN 'New sign-in to your account'
    WHEN 'PASSWORD_CHANGED' THEN 'Your password was changed'
    WHEN 'EMAIL_CHANGED' THEN 'Your account email was changed'
    WHEN 'PHONE_CHANGED' THEN 'Your phone number was changed'
    WHEN 'PROOF_REVIEWED' THEN 'Transaction document review completed'
    WHEN 'DEPOSIT' THEN 'Deposit status updated'
    WHEN 'WITHDRAWAL' THEN 'Withdrawal status updated'
    WHEN 'TRANSFER' THEN 'Transfer status updated'
    WHEN 'PAYMENT' THEN 'Payment status updated'
    WHEN 'CARD' THEN 'Card status updated'
    WHEN 'WALLET_ADJUSTMENT' THEN 'Wallet balance updated'
    WHEN 'SUPPORT_REPLY' THEN 'New reply from SafiPay Support'
    WHEN 'ADDRESS_APPEAL' THEN 'Address appeal reviewed'
    ELSE 'Important account update' END;
  body_text := CASE kind
    WHEN 'ACCOUNT_FROZEN' THEN 'Your account access is restricted. Open SafiPay to review the reason and next steps.'
    WHEN 'ACCOUNT_REOPENED' THEN 'Your account is available again.'
    WHEN 'PROOF_REQUEST' THEN 'SafiPay needs additional information for a transaction. Open the request in your account.'
    WHEN 'KYC_APPROVED' THEN 'Your identity verification is approved.'
    WHEN 'KYC_REJECTED' THEN 'Your identity verification needs attention. Open SafiPay for details.'
    WHEN 'LOGIN' THEN 'A sign-in was recorded for your account.'
    WHEN 'PASSWORD_CHANGED' THEN 'Your account password was changed. Contact SafiPay Support if you did not make this change.'
    WHEN 'EMAIL_CHANGED' THEN 'Your account email was changed. Contact SafiPay Support if you did not make this change.'
    WHEN 'PHONE_CHANGED' THEN 'Your account phone number was changed. Contact SafiPay Support if you did not make this change.'
    WHEN 'PROOF_REVIEWED' THEN 'Your transaction document review is ' || lower(coalesce(payload->>'status','complete')) || '.'
    WHEN 'CARD' THEN 'Your virtual card status is ' || coalesce(payload->>'status','updated') || '.'
    WHEN 'WALLET_ADJUSTMENT' THEN 'A wallet balance adjustment was recorded.'
    WHEN 'SUPPORT_REPLY' THEN 'SafiPay Support sent you a new reply.'
    WHEN 'ADDRESS_APPEAL' THEN 'Your address appeal has been reviewed.'
    ELSE concat_ws(' ', initcap(replace(kind,'_',' ')), nullif(payload->>'status',''),
      CASE WHEN payload ? 'amount' THEN concat(payload->>'amount',' ',coalesce(payload->>'asset','USD')) END) END;
  IF kind IN ('ACCOUNT_FROZEN','ACCOUNT_REOPENED') THEN destination := '/home';
  ELSIF kind IN ('KYC_APPROVED','KYC_REJECTED','VERIFICATION') THEN destination := '/notifications';
  ELSIF kind='PROOF_REQUEST' THEN destination := '/account/requests';
  ELSIF kind='PROOF_REVIEWED' THEN destination := '/account/requests';
  ELSIF kind='SUPPORT_REPLY' THEN destination := '/support';
  ELSIF kind='ADDRESS_APPEAL' THEN destination := '/profile/personal-information';
  ELSIF kind='LOGIN' THEN destination := '/profile/security/login-activity';
  ELSE destination := '/transactions'; END IF;

  INSERT INTO public.notifications(user_id,type,title,message,category,description,body,route,source_event_key)
    SELECT p_user,category_name,title_text,body_text,category_name,body_text,body_text,destination,p_key
  ON CONFLICT (source_event_key) WHERE source_event_key IS NOT NULL DO NOTHING;
  INSERT INTO public.customer_push_outbox(event_key,user_id,event_type,payload)
    VALUES (p_key,p_user,kind,payload)
  ON CONFLICT(event_key) DO NOTHING;
END $$;
REVOKE ALL ON FUNCTION public.queue_customer_in_app_and_push(text,uuid,text,jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.enqueue_customer_push_notice(
  p_key text, p_user uuid, p_type text, p_payload jsonb
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Forbidden'; END IF;
  PERFORM public.queue_customer_in_app_and_push(p_key,p_user,p_type,p_payload);
END $$;
REVOKE ALL ON FUNCTION public.enqueue_customer_push_notice(text,uuid,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.enqueue_customer_push_notice(text,uuid,text,jsonb) TO service_role;

CREATE OR REPLACE FUNCTION public.enqueue_customer_email(p_key text, p_user uuid, p_type text, p_payload jsonb)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF p_user IS NULL THEN RETURN; END IF;
  INSERT INTO public.customer_email_outbox(event_key,user_id,event_type,payload)
    VALUES (p_key,p_user,p_type,coalesce(p_payload,'{}'::jsonb))
  ON CONFLICT(event_key) DO NOTHING;
  PERFORM public.queue_customer_in_app_and_push(p_key,p_user,p_type,p_payload);
END $$;
REVOKE ALL ON FUNCTION public.enqueue_customer_email(text,uuid,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.enqueue_customer_email(text,uuid,text,jsonb) TO service_role;

CREATE OR REPLACE FUNCTION public.claim_customer_pushes(p_limit integer DEFAULT 25)
RETURNS TABLE(id uuid,user_id uuid,event_type text,payload jsonb,attempts integer)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Forbidden'; END IF;
  RETURN QUERY WITH picked AS (
    SELECT o.id FROM public.customer_push_outbox o WHERE o.sent_at IS NULL
      AND o.available_at<=now() AND o.attempts<8
      AND (o.lease_until IS NULL OR o.lease_until<now())
    ORDER BY o.created_at FOR UPDATE SKIP LOCKED LIMIT greatest(1,least(p_limit,100))
  ), claimed AS (
    UPDATE public.customer_push_outbox o SET lease_until=now()+interval '5 minutes',attempts=o.attempts+1
    FROM picked WHERE o.id=picked.id RETURNING o.*
  ) SELECT c.id,c.user_id,c.event_type,c.payload,c.attempts FROM claimed c;
END $$;
REVOKE ALL ON FUNCTION public.claim_customer_pushes(integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_customer_pushes(integer) TO service_role;

CREATE OR REPLACE FUNCTION public.proof_review_customer_notice() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status AND NEW.status IN ('APPROVED','REJECTED') THEN
    PERFORM public.enqueue_customer_email('proof-review:'||NEW.id||':'||NEW.status,
      NEW.user_id,'PROOF_REVIEWED',jsonb_build_object(
        'reference',NEW.transaction_reference,'status',NEW.status));
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.proof_review_customer_notice() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS proof_review_customer_notice ON public.account_proof_requests;
CREATE TRIGGER proof_review_customer_notice AFTER UPDATE ON public.account_proof_requests
  FOR EACH ROW EXECUTE FUNCTION public.proof_review_customer_notice();

CREATE OR REPLACE FUNCTION public.auth_user_customer_security_notice() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  IF NEW.encrypted_password IS DISTINCT FROM OLD.encrypted_password THEN
    PERFORM public.enqueue_customer_email('auth-password:'||NEW.id||':'||gen_random_uuid(),
      NEW.id,'PASSWORD_CHANGED',jsonb_build_object('time',now()));
  END IF;
  IF NEW.email IS DISTINCT FROM OLD.email THEN
    PERFORM public.enqueue_customer_email('auth-email:'||NEW.id||':'||gen_random_uuid(),
      NEW.id,'EMAIL_CHANGED',jsonb_build_object('time',now()));
  END IF;
  IF NEW.phone IS DISTINCT FROM OLD.phone THEN
    PERFORM public.enqueue_customer_email('auth-phone:'||NEW.id||':'||gen_random_uuid(),
      NEW.id,'PHONE_CHANGED',jsonb_build_object('time',now()));
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.auth_user_customer_security_notice() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS auth_user_customer_security_notice ON auth.users;
CREATE TRIGGER auth_user_customer_security_notice AFTER UPDATE ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.auth_user_customer_security_notice();

-- Customer-visible reasons and optional transaction review flags for a restriction case.
CREATE TABLE IF NOT EXISTS public.account_restriction_topics (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
 case_id uuid NOT NULL,
 topic text NOT NULL CHECK (topic IN ('TRANSACTION','IDENTITY','SECURITY','SOURCE_OF_FUNDS','COMPLIANCE','OTHER')),
 transaction_source text CHECK (transaction_source IN ('transactions','card_transactions')),
 transaction_id uuid,
 created_at timestamptz NOT NULL DEFAULT now(),
 CHECK ((transaction_source IS NULL) = (transaction_id IS NULL)),
 CHECK (topic <> 'TRANSACTION' OR transaction_id IS NOT NULL),
 CHECK (char_length(topic)>0)
);
CREATE UNIQUE INDEX IF NOT EXISTS unique_restriction_topic_target ON public.account_restriction_topics
 (user_id,case_id,topic,coalesce(transaction_source,''),coalesce(transaction_id,'00000000-0000-0000-0000-000000000000'::uuid));
ALTER TABLE public.account_restriction_topics ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.account_restriction_topics FROM anon,authenticated;
GRANT SELECT ON public.account_restriction_topics TO authenticated;
GRANT ALL ON public.account_restriction_topics TO service_role;
DROP POLICY IF EXISTS own_restriction_topics ON public.account_restriction_topics;
CREATE POLICY own_restriction_topics ON public.account_restriction_topics FOR SELECT TO authenticated
 USING (user_id=auth.uid() AND EXISTS (
   SELECT 1 FROM public.profiles p WHERE p.id=auth.uid() AND p.is_blacklisted AND p.restriction_case_id=case_id
 ));

CREATE OR REPLACE FUNCTION public.admin_freeze_with_topics(p_user uuid,p_reason text,p_instructions text,p_topics jsonb)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE item jsonb; t text; src text; tx uuid; c uuid; seen text[] := '{}';
BEGIN
 IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Forbidden'; END IF;
 IF p_topics IS NULL OR jsonb_typeof(p_topics)<>'array' OR jsonb_array_length(p_topics) NOT BETWEEN 1 AND 8 THEN
  RAISE EXCEPTION 'Select at least one restriction topic'; END IF;
 FOR item IN SELECT value FROM jsonb_array_elements(p_topics) LOOP
  t := item->>'topic'; src := nullif(item->>'source',''); tx := nullif(item->>'transactionId','')::uuid;
  IF t IS NULL OR t NOT IN ('TRANSACTION','IDENTITY','SECURITY','SOURCE_OF_FUNDS','COMPLIANCE','OTHER') THEN
   RAISE EXCEPTION 'Invalid or duplicate topic'; END IF;
  IF (t||':'||coalesce(src,'')||':'||coalesce(tx::text,''))=ANY(seen) THEN RAISE EXCEPTION 'Duplicate topic target'; END IF;
  seen := array_append(seen,t||':'||coalesce(src,'')||':'||coalesce(tx::text,''));
  IF (src IS NULL) <> (tx IS NULL) OR (t='TRANSACTION' AND tx IS NULL) THEN RAISE EXCEPTION 'Select a transaction'; END IF;
  IF src IS NOT NULL THEN
   IF src='transactions' THEN
    IF NOT EXISTS (SELECT 1 FROM public.transactions x WHERE x.id=tx AND (x.user_id=p_user OR x.counterparty_user_id=p_user)) THEN RAISE EXCEPTION 'Transaction does not belong to customer'; END IF;
   ELSIF src='card_transactions' THEN
    IF NOT EXISTS (SELECT 1 FROM public.card_transactions x WHERE x.id=tx AND x.user_id=p_user) THEN RAISE EXCEPTION 'Card transaction does not belong to customer'; END IF;
   ELSE RAISE EXCEPTION 'Invalid transaction source'; END IF;
  END IF;
 END LOOP;
 PERFORM public.admin_set_account_restriction(p_user,true,p_reason,p_instructions);
 SELECT restriction_case_id INTO c FROM public.profiles WHERE id=p_user;
 IF c IS NULL THEN RAISE EXCEPTION 'Restriction case unavailable'; END IF;
 DELETE FROM public.account_restriction_topics WHERE user_id=p_user AND case_id=c;
 FOR item IN SELECT value FROM jsonb_array_elements(p_topics) LOOP
  INSERT INTO public.account_restriction_topics(user_id,case_id,topic,transaction_source,transaction_id)
  VALUES(p_user,c,item->>'topic',nullif(item->>'source',''),nullif(item->>'transactionId','')::uuid);
 END LOOP;
END $$;
REVOKE ALL ON FUNCTION public.admin_freeze_with_topics(uuid,text,text,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.admin_freeze_with_topics(uuid,text,text,jsonb) TO service_role;

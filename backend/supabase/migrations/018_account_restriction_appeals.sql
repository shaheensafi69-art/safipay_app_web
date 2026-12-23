-- Private evidence and review queue for account restriction appeals.
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS restriction_case_id uuid;
UPDATE public.profiles SET restriction_case_id=gen_random_uuid()
 WHERE is_blacklisted AND restriction_case_id IS NULL;

CREATE OR REPLACE FUNCTION public.assign_restriction_case() RETURNS trigger
LANGUAGE plpgsql SET search_path=public,pg_temp AS $$
BEGIN
  IF NEW.is_blacklisted IS DISTINCT FROM OLD.is_blacklisted THEN
    NEW.restriction_case_id := CASE WHEN NEW.is_blacklisted THEN gen_random_uuid() ELSE NULL END;
  ELSE
    NEW.restriction_case_id := OLD.restriction_case_id;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS assign_restriction_case ON public.profiles;
CREATE TRIGGER assign_restriction_case BEFORE UPDATE ON public.profiles
 FOR EACH ROW EXECUTE FUNCTION public.assign_restriction_case();

INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
 VALUES ('account-appeal-evidence','account-appeal-evidence',false,15728640,
 ARRAY['application/pdf','image/jpeg','image/png','image/webp'])
 ON CONFLICT(id) DO NOTHING;
DROP POLICY IF EXISTS appeal_evidence_insert ON storage.objects;
CREATE POLICY appeal_evidence_insert ON storage.objects FOR INSERT TO authenticated
 WITH CHECK (bucket_id='account-appeal-evidence' AND (storage.foldername(name))[1]=auth.uid()::text);
DROP POLICY IF EXISTS appeal_evidence_read ON storage.objects;
CREATE POLICY appeal_evidence_read ON storage.objects FOR SELECT TO authenticated
 USING (bucket_id='account-appeal-evidence' AND (storage.foldername(name))[1]=auth.uid()::text);

CREATE TABLE IF NOT EXISTS public.account_restriction_appeals (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
 case_id uuid NOT NULL,
 explanation text NOT NULL CHECK (char_length(trim(explanation)) BETWEEN 10 AND 4000),
 object_key text,
 status text NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING','APPROVED','REJECTED')),
 review_note text,
 reviewed_by text,
 created_at timestamptz NOT NULL DEFAULT now(),
 reviewed_at timestamptz
);
CREATE UNIQUE INDEX IF NOT EXISTS one_pending_restriction_appeal
 ON public.account_restriction_appeals(user_id,case_id) WHERE status='PENDING';
ALTER TABLE public.account_restriction_appeals ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.account_restriction_appeals FROM anon,authenticated;
GRANT SELECT ON public.account_restriction_appeals TO authenticated;
GRANT ALL ON public.account_restriction_appeals TO service_role;
DROP POLICY IF EXISTS own_restriction_appeals ON public.account_restriction_appeals;
CREATE POLICY own_restriction_appeals ON public.account_restriction_appeals
 FOR SELECT TO authenticated USING (user_id=auth.uid());

CREATE OR REPLACE FUNCTION public.submit_restriction_appeal(p_explanation text,p_object_key text DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE c uuid; frozen boolean; result uuid;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
 IF p_explanation IS NULL OR char_length(trim(p_explanation)) NOT BETWEEN 10 AND 4000 THEN
   RAISE EXCEPTION 'Explanation must contain 10 to 4000 characters'; END IF;
 SELECT is_blacklisted,restriction_case_id INTO frozen,c FROM public.profiles WHERE id=auth.uid() FOR UPDATE;
 IF NOT coalesce(frozen,false) OR c IS NULL THEN RAISE EXCEPTION 'Account is not restricted'; END IF;
 IF p_object_key IS NOT NULL AND (
   split_part(p_object_key,'/',1)<>auth.uid()::text OR
   NOT EXISTS (SELECT 1 FROM storage.objects WHERE bucket_id='account-appeal-evidence' AND name=p_object_key)
 ) THEN RAISE EXCEPTION 'Invalid evidence'; END IF;
 INSERT INTO public.account_restriction_appeals(user_id,case_id,explanation,object_key)
 VALUES(auth.uid(),c,trim(p_explanation),p_object_key) RETURNING id INTO result;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION public.submit_restriction_appeal(text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.submit_restriction_appeal(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.review_restriction_appeal(p_id uuid,p_status text,p_note text,p_reviewer text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE a public.account_restriction_appeals; c uuid; frozen boolean;
BEGIN
 IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Forbidden'; END IF;
 IF p_status NOT IN ('APPROVED','REJECTED') OR nullif(trim(p_note),'') IS NULL OR char_length(p_note)>2000 THEN
   RAISE EXCEPTION 'Decision and customer response required'; END IF;
 SELECT * INTO a FROM public.account_restriction_appeals WHERE id=p_id FOR UPDATE;
 IF NOT FOUND OR a.status<>'PENDING' THEN RAISE EXCEPTION 'Appeal is no longer pending'; END IF;
 SELECT is_blacklisted,restriction_case_id INTO frozen,c FROM public.profiles WHERE id=a.user_id FOR UPDATE;
 IF NOT coalesce(frozen,false) OR c IS DISTINCT FROM a.case_id THEN RAISE EXCEPTION 'Restriction has changed'; END IF;
 IF p_status='APPROVED' THEN
   PERFORM public.admin_set_account_restriction(a.user_id,false,NULL,NULL);
 END IF;
 UPDATE public.account_restriction_appeals SET status=p_status,review_note=trim(p_note),
 reviewed_by=p_reviewer,reviewed_at=now() WHERE id=p_id;
 RETURN a.user_id;
END $$;
REVOKE ALL ON FUNCTION public.review_restriction_appeal(uuid,text,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.review_restriction_appeal(uuid,text,text,text) TO service_role;

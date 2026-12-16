-- Prevent repeat sign-ups that reuse a verified email, phone, or identity
-- number. Email uniqueness is also enforced by Supabase Auth itself.
CREATE OR REPLACE FUNCTION public.reject_duplicate_signup_identity()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
DECLARE
  meta jsonb := COALESCE(NEW.raw_user_meta_data, '{}'::jsonb);
  phone_key text := regexp_replace(COALESCE(meta->>'phone_number', meta->>'phone', ''), '[^0-9]', '', 'g');
  document_key text := regexp_replace(lower(COALESCE(meta->>'passport_or_id_number', '')), '[^a-z0-9]', '', 'g');
  personal_key text := regexp_replace(lower(COALESCE(meta->>'personal_number', '')), '[^a-z0-9]', '', 'g');
  full_name_key text := regexp_replace(lower(trim(COALESCE(meta->>'full_name', ''))), '\s+', ' ', 'g');
  dob_key text := COALESCE(meta->>'date_of_birth', '');
  duplicate_person boolean := false;
BEGIN
  IF phone_key <> '' THEN
    PERFORM pg_advisory_xact_lock(hashtext('signup-phone:' || phone_key));
    IF EXISTS (
      SELECT 1 FROM auth.users u
      WHERE regexp_replace(COALESCE(u.raw_user_meta_data->>'phone_number', u.raw_user_meta_data->>'phone', ''), '[^0-9]', '', 'g') = phone_key
    ) THEN
      RAISE EXCEPTION 'SAFIPAY_DUPLICATE_IDENTITY: phone already registered'
        USING ERRCODE = '23505';
    END IF;
  END IF;

  IF document_key <> '' THEN
    PERFORM pg_advisory_xact_lock(hashtext('signup-document:' || document_key));
    IF EXISTS (
      SELECT 1 FROM auth.users u
      WHERE regexp_replace(lower(COALESCE(u.raw_user_meta_data->>'passport_or_id_number', '')), '[^a-z0-9]', '', 'g') = document_key
         OR regexp_replace(lower(COALESCE(u.raw_user_meta_data->>'personal_number', '')), '[^a-z0-9]', '', 'g') = document_key
    ) THEN
      RAISE EXCEPTION 'SAFIPAY_DUPLICATE_IDENTITY: identity document already registered'
        USING ERRCODE = '23505';
    END IF;
  END IF;

  IF personal_key <> '' THEN
    PERFORM pg_advisory_xact_lock(hashtext('signup-document:' || personal_key));
    IF EXISTS (
      SELECT 1 FROM auth.users u
      WHERE regexp_replace(lower(COALESCE(u.raw_user_meta_data->>'passport_or_id_number', '')), '[^a-z0-9]', '', 'g') = personal_key
         OR regexp_replace(lower(COALESCE(u.raw_user_meta_data->>'personal_number', '')), '[^a-z0-9]', '', 'g') = personal_key
    ) THEN
      RAISE EXCEPTION 'SAFIPAY_DUPLICATE_IDENTITY: identity document already registered'
        USING ERRCODE = '23505';
    END IF;
  END IF;

  -- A second account with the same legal name and birth date needs a manual
  -- identity review before it can pass KYC, even when it presents a different
  -- document type. This catches passport-vs-national-ID account splitting.
  IF full_name_key <> '' AND dob_key <> '' THEN
    PERFORM pg_advisory_xact_lock(
      hashtext('signup-person:' || full_name_key || ':' || dob_key)
    );
    IF EXISTS (
      SELECT 1 FROM auth.users u
      WHERE u.email_confirmed_at IS NOT NULL
        AND regexp_replace(lower(trim(COALESCE(u.raw_user_meta_data->>'full_name', ''))), '\s+', ' ', 'g') = full_name_key
        AND COALESCE(u.raw_user_meta_data->>'date_of_birth', '') = dob_key
    ) THEN
      RAISE EXCEPTION 'SAFIPAY_DUPLICATE_IDENTITY: identity requires manual review'
        USING ERRCODE = '23505';
    END IF;
    IF to_regclass('public.kyc_verifications') IS NOT NULL THEN
      EXECUTE $q$
        SELECT EXISTS (
          SELECT 1
          FROM public.kyc_verifications k
          JOIN auth.users u ON u.id = k.user_id
          WHERE regexp_replace(lower(trim(COALESCE(k.full_name, ''))), '\s+', ' ', 'g') = $1
            AND k.date_of_birth::text = $2
            AND k.status IN ('PENDING', 'APPROVED')
        )
      $q$ INTO duplicate_person USING full_name_key, dob_key;
      IF duplicate_person THEN
        RAISE EXCEPTION 'SAFIPAY_DUPLICATE_IDENTITY: identity requires manual review'
          USING ERRCODE = '23505';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS safipay_reject_duplicate_signup_identity ON auth.users;
CREATE TRIGGER safipay_reject_duplicate_signup_identity
  BEFORE INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.reject_duplicate_signup_identity();

-- KYC is the final guard as well: a second account cannot submit the same
-- normalized passport/ID number, regardless of the document type selected.
CREATE OR REPLACE FUNCTION public.reject_duplicate_kyc_document()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  document_key text := regexp_replace(lower(trim(COALESCE(NEW.document_number, ''))), '[^a-z0-9]', '', 'g');
  duplicate_found boolean := false;
  duplicate_person boolean := false;
  person_key text := regexp_replace(lower(trim(COALESCE(to_jsonb(NEW)->>'full_name', ''))), '\s+', ' ', 'g');
  dob_key text := COALESCE(to_jsonb(NEW)->>'date_of_birth', '');
BEGIN
  IF document_key <> '' THEN
    PERFORM pg_advisory_xact_lock(hashtext('kyc-document:' || document_key));
    EXECUTE format(
      'SELECT EXISTS (SELECT 1 FROM public.%I k WHERE k.user_id <> $1 AND regexp_replace(lower(trim(COALESCE(k.document_number, ''''))), ''[^a-z0-9]'', '''', ''g'') = $2)',
      TG_TABLE_NAME
    ) INTO duplicate_found USING NEW.user_id, document_key;
    IF duplicate_found THEN
      RAISE EXCEPTION 'SAFIPAY_DUPLICATE_IDENTITY: identity document already belongs to another account'
        USING ERRCODE = '23505';
    END IF;
  END IF;

  IF TG_TABLE_NAME = 'kyc_verifications' AND person_key <> '' AND dob_key <> '' THEN
    PERFORM pg_advisory_xact_lock(hashtext('kyc-person:' || person_key || ':' || dob_key));
    EXECUTE format(
      'SELECT EXISTS (SELECT 1 FROM public.%I k WHERE k.user_id <> $1 AND regexp_replace(lower(trim(COALESCE(k.full_name, ''''))), ''\s+'', '' '', ''g'') = $2 AND k.date_of_birth::text = $3 AND k.status IN (''PENDING'', ''APPROVED''))',
      TG_TABLE_NAME
    ) INTO duplicate_person USING NEW.user_id, person_key, dob_key;
    IF duplicate_person THEN
      RAISE EXCEPTION 'SAFIPAY_DUPLICATE_IDENTITY: identity details already belong to another account'
        USING ERRCODE = '23505';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS safipay_reject_duplicate_document ON public.kyc_submissions;
CREATE TRIGGER safipay_reject_duplicate_document
  BEFORE INSERT OR UPDATE OF document_number, user_id, status ON public.kyc_submissions
  FOR EACH ROW EXECUTE FUNCTION public.reject_duplicate_kyc_document();

DO $$
BEGIN
  IF to_regclass('public.kyc_verifications') IS NOT NULL THEN
    EXECUTE 'DROP TRIGGER IF EXISTS safipay_reject_duplicate_document ON public.kyc_verifications';
    EXECUTE 'CREATE TRIGGER safipay_reject_duplicate_document BEFORE INSERT OR UPDATE OF document_number, user_id, status ON public.kyc_verifications FOR EACH ROW EXECUTE FUNCTION public.reject_duplicate_kyc_document()';
  END IF;
END;
$$;

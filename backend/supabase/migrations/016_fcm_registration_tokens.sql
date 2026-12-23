-- FCM registration tokens, rather than Firebase Installation IDs, are used by
-- Firebase Admin SDK to address devices. Keep a generous bound for token size.
CREATE OR REPLACE FUNCTION public.register_push_device(p_fid text, p_platform text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE uid uuid := auth.uid();
BEGIN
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

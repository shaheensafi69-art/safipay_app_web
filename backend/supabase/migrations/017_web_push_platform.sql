-- Allow 'web' platform alongside 'android' and 'ios' in user_push_devices & register_push_device
ALTER TABLE public.user_push_devices
  DROP CONSTRAINT IF EXISTS user_push_devices_platform_check;

ALTER TABLE public.user_push_devices
  ADD CONSTRAINT user_push_devices_platform_check
  CHECK (platform IN ('android', 'ios', 'web'));

CREATE OR REPLACE FUNCTION public.register_push_device(p_fid text, p_platform text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE uid uuid := auth.uid();
BEGIN
  IF uid IS NULL OR length(p_fid) NOT BETWEEN 32 AND 4096 OR
     p_fid ~ '[[:space:]]' OR
     p_platform NOT IN ('android', 'ios', 'web') THEN
    RAISE EXCEPTION 'Invalid push device';
  END IF;
  DELETE FROM public.user_push_devices WHERE installation_id = p_fid AND user_id <> uid;
  IF (SELECT count(*) FROM public.user_push_devices WHERE user_id = uid AND installation_id <> p_fid) >= 4
     AND NOT EXISTS (SELECT 1 FROM public.user_push_devices WHERE user_id = uid AND installation_id = p_fid) THEN
    RAISE EXCEPTION 'A maximum of four devices can receive push notifications';
  END IF;
  INSERT INTO public.user_push_devices(installation_id, user_id, platform, last_seen_at)
    VALUES (p_fid, uid, p_platform, now())
    ON CONFLICT (installation_id) DO UPDATE SET
      user_id = excluded.user_id,
      platform = excluded.platform,
      last_seen_at = now();
END;
$$;

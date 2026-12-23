-- Keep Telegram recipients in sync with staff changes immediately.
CREATE OR REPLACE FUNCTION public.sync_staff_telegram_recipient()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  old_chat text;
  new_chat text;
BEGIN
  IF TG_OP <> 'INSERT' THEN
    old_chat := nullif(btrim(OLD.telegram_chat_id), '');
  END IF;
  IF TG_OP <> 'DELETE' THEN
    new_chat := nullif(btrim(NEW.telegram_chat_id), '');
  END IF;

  IF old_chat IS NOT NULL AND
     (TG_OP = 'DELETE' OR old_chat IS DISTINCT FROM new_chat OR NOT NEW.is_active) THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.admin_staff_accounts
      WHERE nullif(btrim(telegram_chat_id), '') = old_chat AND is_active = true
    ) THEN
      UPDATE public.telegram_admin_recipients SET is_active = false WHERE chat_id = old_chat;
    END IF;
  END IF;

  IF TG_OP <> 'DELETE' AND new_chat IS NOT NULL AND NEW.is_active = true THEN
    INSERT INTO public.telegram_admin_recipients (chat_id, admin_name, role, is_active)
    VALUES (new_chat, NEW.full_name, NEW.role, true)
    ON CONFLICT (chat_id) DO UPDATE SET
      admin_name = EXCLUDED.admin_name, role = EXCLUDED.role, is_active = true;
  END IF;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS sync_staff_telegram_recipient ON public.admin_staff_accounts;
CREATE TRIGGER sync_staff_telegram_recipient
AFTER INSERT OR UPDATE OR DELETE ON public.admin_staff_accounts
FOR EACH ROW EXECUTE FUNCTION public.sync_staff_telegram_recipient();

INSERT INTO public.telegram_admin_recipients (chat_id, admin_name, role, is_active)
SELECT DISTINCT ON (btrim(telegram_chat_id)) btrim(telegram_chat_id), full_name, role, true
FROM public.admin_staff_accounts
WHERE is_active = true AND nullif(btrim(telegram_chat_id), '') IS NOT NULL
ORDER BY btrim(telegram_chat_id), created_at
ON CONFLICT (chat_id) DO UPDATE SET
  admin_name = EXCLUDED.admin_name, role = EXCLUDED.role, is_active = true;

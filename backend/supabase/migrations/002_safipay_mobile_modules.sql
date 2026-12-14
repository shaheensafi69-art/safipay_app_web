-- ==============================================================================
-- SAFIPAY MOBILE MODULES: ADDRESS APPEALS, PREFERENCES, LIVE SUPPORT & TELEGRAM
-- File: backend/supabase/migrations/002_safipay_mobile_modules.sql
-- ==============================================================================

-- 1. Address Change Appeals (Admin review queue for locked user addresses)
CREATE TABLE IF NOT EXISTS public.address_change_appeals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  current_address TEXT,
  requested_street TEXT NOT NULL,
  requested_city TEXT NOT NULL,
  requested_postal_code TEXT,
  requested_country TEXT NOT NULL,
  reason TEXT NOT NULL,
  proof_r2_key TEXT,
  status VARCHAR(24) NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED')),
  admin_notes TEXT,
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.address_change_appeals ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own address appeals" ON public.address_change_appeals;
CREATE POLICY "Users can view own address appeals"
  ON public.address_change_appeals FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own address appeals" ON public.address_change_appeals;
CREATE POLICY "Users can insert own address appeals"
  ON public.address_change_appeals FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Service role full access address appeals" ON public.address_change_appeals;
CREATE POLICY "Service role full access address appeals"
  ON public.address_change_appeals FOR ALL
  USING (auth.role() = 'service_role');

-- 2. Notification Preferences (Real DB persistence)
CREATE TABLE IF NOT EXISTS public.notification_preferences (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  tx_alerts BOOLEAN NOT NULL DEFAULT TRUE,
  deposit_transfer_alerts BOOLEAN NOT NULL DEFAULT TRUE,
  card_lifecycle_alerts BOOLEAN NOT NULL DEFAULT TRUE,
  security_alerts BOOLEAN NOT NULL DEFAULT TRUE,
  account_notices BOOLEAN NOT NULL DEFAULT TRUE,
  push_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  email_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.notification_preferences ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can manage own notification prefs" ON public.notification_preferences;
CREATE POLICY "Users can manage own notification prefs"
  ON public.notification_preferences FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- 3. Privacy Settings (Real DB persistence)
CREATE TABLE IF NOT EXISTS public.privacy_settings (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  searchable_by_tag BOOLEAN NOT NULL DEFAULT TRUE,
  searchable_by_email BOOLEAN NOT NULL DEFAULT TRUE,
  searchable_by_phone BOOLEAN NOT NULL DEFAULT TRUE,
  show_avatar_in_p2p BOOLEAN NOT NULL DEFAULT TRUE,
  hide_amounts_in_notifications BOOLEAN NOT NULL DEFAULT FALSE,
  analytics_opt_in BOOLEAN NOT NULL DEFAULT FALSE,
  last_export_requested_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.privacy_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can manage own privacy settings" ON public.privacy_settings;
CREATE POLICY "Users can manage own privacy settings"
  ON public.privacy_settings FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- 4. Support Live Chat Threads & Real-Time Messages
CREATE TABLE IF NOT EXISTS public.support_chat_threads (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  subject TEXT NOT NULL DEFAULT 'Live Concierge Support',
  status VARCHAR(24) NOT NULL DEFAULT 'OPEN'
    CHECK (status IN ('OPEN', 'ASSIGNED', 'RESOLVED', 'CLOSED')),
  assigned_admin_id UUID,
  assigned_admin_name TEXT,
  admin_joined_at TIMESTAMPTZ,
  last_message_preview TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.support_chat_threads ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can manage own support threads" ON public.support_chat_threads;
CREATE POLICY "Users can manage own support threads"
  ON public.support_chat_threads FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.support_chat_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  thread_id UUID NOT NULL REFERENCES public.support_chat_threads(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sender_role VARCHAR(16) NOT NULL CHECK (sender_role IN ('USER', 'ADMIN', 'SYSTEM')),
  sender_name TEXT NOT NULL,
  message TEXT NOT NULL,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.support_chat_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view messages in own threads" ON public.support_chat_messages;
CREATE POLICY "Users can view messages in own threads"
  ON public.support_chat_messages FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.support_chat_threads t
      WHERE t.id = thread_id AND t.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "Users can insert messages in own threads" ON public.support_chat_messages;
CREATE POLICY "Users can insert messages in own threads"
  ON public.support_chat_messages FOR INSERT
  WITH CHECK (
    auth.uid() = user_id AND
    EXISTS (
      SELECT 1 FROM public.support_chat_threads t
      WHERE t.id = thread_id AND t.user_id = auth.uid()
    )
  );

-- 5. Telegram Admin Notification Recipients (Multi-admin scalable list)
CREATE TABLE IF NOT EXISTS public.telegram_admin_recipients (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id TEXT NOT NULL UNIQUE,
  admin_name TEXT NOT NULL,
  role VARCHAR(32) NOT NULL DEFAULT 'ADMIN',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.telegram_admin_recipients ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Service role only telegram recipients" ON public.telegram_admin_recipients;
CREATE POLICY "Service role only telegram recipients"
  ON public.telegram_admin_recipients FOR ALL
  USING (auth.role() = 'service_role');

INSERT INTO public.telegram_admin_recipients (chat_id, admin_name, role, is_active)
VALUES ('5195615040', 'Primary Founder Admin', 'SUPER_ADMIN', TRUE)
ON CONFLICT (chat_id) DO NOTHING;

-- 6. Ensure support_tickets has ticket_ref & description columns
ALTER TABLE public.support_tickets
  ADD COLUMN IF NOT EXISTS ticket_ref VARCHAR(40),
  ADD COLUMN IF NOT EXISTS description TEXT;

-- 7. Ensure users can read/insert own kyc_verifications & security_audit_logs
ALTER TABLE public.kyc_verifications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own kyc verifications" ON public.kyc_verifications;
CREATE POLICY "Users can view own kyc verifications"
  ON public.kyc_verifications FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own kyc verifications" ON public.kyc_verifications;
CREATE POLICY "Users can insert own kyc verifications"
  ON public.kyc_verifications FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own kyc verifications" ON public.kyc_verifications;
CREATE POLICY "Users can update own kyc verifications"
  ON public.kyc_verifications FOR UPDATE
  USING (auth.uid() = user_id);

ALTER TABLE public.security_audit_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own security audit logs" ON public.security_audit_logs;
CREATE POLICY "Users can view own security audit logs"
  ON public.security_audit_logs FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert own security audit logs" ON public.security_audit_logs;
CREATE POLICY "Users can insert own security audit logs"
  ON public.security_audit_logs FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- 8. Enable Supabase Realtime for live support chat tables
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'support_chat_threads'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.support_chat_threads;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'support_chat_messages'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.support_chat_messages;
  END IF;
END $$;

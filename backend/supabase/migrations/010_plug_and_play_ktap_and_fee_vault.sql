-- ==============================================================================
-- SAFIPAY PLUG-AND-PLAY KTAP VAULT CREDENTIALS & MULTI-STREAM FEE COLUMNS
-- File: backend/supabase/migrations/010_plug_and_play_ktap_and_fee_vault.sql
-- ==============================================================================

ALTER TABLE public.wallet_provider_credentials
  ADD COLUMN IF NOT EXISTS encrypted_ktap_api_key TEXT,
  ADD COLUMN IF NOT EXISTS encrypted_ktap_webhook_secret TEXT,
  ADD COLUMN IF NOT EXISTS ktap_base_url TEXT DEFAULT 'https://virtual.ktap.io/api/partner/v1',
  ADD COLUMN IF NOT EXISTS ktap_webhook_url TEXT DEFAULT 'https://bustling-pink-squid-88.hostingersite.com/api/ktap/webhook',
  ADD COLUMN IF NOT EXISTS ktap_auto_approve_3ds BOOLEAN NOT NULL DEFAULT TRUE;

ALTER TABLE public.platform_settings
  ADD COLUMN IF NOT EXISTS deposit_fee_fixed_usd NUMERIC(10,4) NOT NULL DEFAULT 0.0000,
  ADD COLUMN IF NOT EXISTS card_monthly_fee_usd NUMERIC(10,4) NOT NULL DEFAULT 2.9900,
  ADD COLUMN IF NOT EXISTS card_topup_fee_percent NUMERIC(6,3) NOT NULL DEFAULT 1.500,
  ADD COLUMN IF NOT EXISTS card_unload_fee_percent NUMERIC(6,3) NOT NULL DEFAULT 1.000,
  ADD COLUMN IF NOT EXISTS p2p_transfer_fee_flat_usd NUMERIC(10,4) NOT NULL DEFAULT 0.2500,
  ADD COLUMN IF NOT EXISTS crypto_withdrawal_fee_fixed_usd NUMERIC(10,4) NOT NULL DEFAULT 2.0000,
  ADD COLUMN IF NOT EXISTS crypto_withdrawal_fee_percent NUMERIC(6,3) NOT NULL DEFAULT 1.000;

ALTER TABLE public.wallet_deposits
  ADD COLUMN IF NOT EXISTS fee_amount NUMERIC(24,6) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS net_credited_amount NUMERIC(24,6);

-- ==============================================================================
-- SAFIPAY CRYPTO VAULT: SERVER-ONLY ENCRYPTED PROVIDER CREDENTIALS
-- File: backend/supabase/migrations/009_wallet_provider_credentials.sql
-- Security: Strictly service_role ONLY. Never readable/writable by anon or app clients.
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.wallet_provider_credentials (
  id TEXT PRIMARY KEY DEFAULT 'tatum_default',
  environment TEXT NOT NULL DEFAULT 'testnet' CHECK (environment IN ('testnet', 'mainnet')),
  encrypted_testnet_api_key TEXT,
  encrypted_mainnet_api_key TEXT,
  encrypted_webhook_hmac_secret TEXT,
  public_webhook_base_url TEXT DEFAULT 'https://bustling-pink-squid-88.hostingersite.com',
  updated_by TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.wallet_provider_credentials ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.wallet_provider_credentials FROM PUBLIC;
REVOKE ALL ON TABLE public.wallet_provider_credentials FROM anon;
REVOKE ALL ON TABLE public.wallet_provider_credentials FROM authenticated;
GRANT ALL ON TABLE public.wallet_provider_credentials TO service_role;

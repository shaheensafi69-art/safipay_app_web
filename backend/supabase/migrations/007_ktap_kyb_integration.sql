-- ==============================================================================
-- SAFIPAY KYB CARDS & KTAP PARTNER V1 PRODUCTION INTEGRATION SCHEMA
-- Migration: 007_ktap_kyb_integration.sql
-- Safe, non-destructive extension preserving all existing tables & customer data.
-- ==============================================================================

-- 1. Extend card_status_enum if present on public.cards
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_type WHERE typname = 'card_status_enum') THEN
    ALTER TYPE public.card_status_enum ADD VALUE IF NOT EXISTS 'ACTIVE';
    ALTER TYPE public.card_status_enum ADD VALUE IF NOT EXISTS 'FROZEN';
    ALTER TYPE public.card_status_enum ADD VALUE IF NOT EXISTS 'BLOCKED';
    ALTER TYPE public.card_status_enum ADD VALUE IF NOT EXISTS 'EXPIRED';
    ALTER TYPE public.card_status_enum ADD VALUE IF NOT EXISTS 'DELETED';
    ALTER TYPE public.card_status_enum ADD VALUE IF NOT EXISTS 'CLOSED';
  END IF;
END $$;

-- 2. Extend public.virtual_cards with full KTAP metadata & status lifecycle
ALTER TABLE IF EXISTS public.virtual_cards
  ADD COLUMN IF NOT EXISTS partner_ref VARCHAR(128),
  ADD COLUMN IF NOT EXISTS card_holder_name VARCHAR(64),
  ADD COLUMN IF NOT EXISTS phone_country_code INT,
  ADD COLUMN IF NOT EXISTS provider_status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
  ADD COLUMN IF NOT EXISTS three_ds_method VARCHAR(24) NOT NULL DEFAULT 'webhook',
  ADD COLUMN IF NOT EXISTS daily_limit_usd NUMERIC(18,4),
  ADD COLUMN IF NOT EXISTS weekly_limit_usd NUMERIC(18,4),
  ADD COLUMN IF NOT EXISTS monthly_limit_usd NUMERIC(18,4),
  ADD COLUMN IF NOT EXISTS issuance_idempotency_key VARCHAR(128) UNIQUE,
  ADD COLUMN IF NOT EXISTS ktap_balance_as_of TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE IF EXISTS public.virtual_cards
  DROP CONSTRAINT IF EXISTS virtual_cards_status_check;

ALTER TABLE IF EXISTS public.virtual_cards
  ADD CONSTRAINT virtual_cards_status_check
  CHECK (status IN ('ACTIVE', 'FROZEN', 'BLOCKED', 'EXPIRED', 'DELETED', 'CLOSED'));

ALTER TABLE IF EXISTS public.cards
  ADD COLUMN IF NOT EXISTS ktap_card_id VARCHAR(128),
  ADD COLUMN IF NOT EXISTS partner_ref VARCHAR(128),
  ADD COLUMN IF NOT EXISTS card_holder_name VARCHAR(64),
  ADD COLUMN IF NOT EXISTS provider_status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
  ADD COLUMN IF NOT EXISTS three_ds_method VARCHAR(24) NOT NULL DEFAULT 'webhook',
  ADD COLUMN IF NOT EXISTS ktap_balance_as_of TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_cards_ktap_card_id ON public.cards(ktap_card_id);
CREATE INDEX IF NOT EXISTS idx_virtual_cards_partner_ref ON public.virtual_cards(partner_ref);

-- 3. Extend public.card_transactions with KTAP precision & settlement/decline fields
ALTER TABLE IF EXISTS public.card_transactions
  ADD COLUMN IF NOT EXISTS ktap_card_id VARCHAR(128),
  ADD COLUMN IF NOT EXISTS partner_ref VARCHAR(128),
  ADD COLUMN IF NOT EXISTS merchant_country VARCHAR(8),
  ADD COLUMN IF NOT EXISTS mcc_category TEXT,
  ADD COLUMN IF NOT EXISTS fee_basis_usd NUMERIC(18,6),
  ADD COLUMN IF NOT EXISTS exchange_rate NUMERIC(18,8),
  ADD COLUMN IF NOT EXISTS provider_fee_usd NUMERIC(18,6) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS client_fee_usd NUMERIC(18,6) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS fee_breakdown JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS decline_reason_json JSONB,
  ADD COLUMN IF NOT EXISTS is_pending BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS delivery_status VARCHAR(32),
  ADD COLUMN IF NOT EXISTS raw_event_id VARCHAR(128),
  ADD COLUMN IF NOT EXISTS occurred_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE IF EXISTS public.card_transactions
  DROP CONSTRAINT IF EXISTS card_transactions_tx_type_check;

ALTER TABLE IF EXISTS public.card_transactions
  ADD CONSTRAINT card_transactions_tx_type_check
  CHECK (tx_type IN (
    'AUTHORIZATION', 'SETTLEMENT', 'CLEARED', 'REFUND', 'REVERSAL',
    'VISA_DIRECT_DEPOSIT', 'DECLINED', 'DEPOSIT'
  ));

ALTER TABLE IF EXISTS public.card_transactions
  DROP CONSTRAINT IF EXISTS card_transactions_status_check;

ALTER TABLE IF EXISTS public.card_transactions
  ADD CONSTRAINT card_transactions_status_check
  CHECK (status IN ('PENDING', 'COMPLETED', 'SETTLED', 'DECLINED', 'REVERSED', 'REFUNDED'));

-- 4. Immutable KTAP Double-Entry & Reconciliation Ledger + System Accounts
INSERT INTO public.system_ledger_accounts (account_code, description) VALUES
  ('REVENUE_CARD_FX_SHARE', 'SafiPay client markup share from KTAP card spend'),
  ('KTAP_RECONCILIATION_SUSPENSE', 'Pending / ambiguous KTAP balance or settlement adjustments')
ON CONFLICT (account_code) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.ktap_ledger_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tx_group_id UUID NOT NULL DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  card_id UUID,
  ktap_card_id VARCHAR(128),
  account_code VARCHAR(64) NOT NULL,
  entry_type VARCHAR(10) NOT NULL CHECK (entry_type IN ('DEBIT', 'CREDIT')),
  kind VARCHAR(32) NOT NULL CHECK (kind IN (
    'funding', 'fee', 'card_topup', 'unload', 'refund', 'adjustment',
    'card_issuance', 'card_purchase', 'card_reversal', 'visa_direct'
  )),
  amount_usd NUMERIC(20,10) NOT NULL,
  balance_after_usd NUMERIC(20,10),
  ktap_reference VARCHAR(192),
  idempotency_key VARCHAR(192) UNIQUE,
  description TEXT,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  provider_created_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.ktap_ledger_entries ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users view own ktap ledger entries" ON public.ktap_ledger_entries;
CREATE POLICY "Users view own ktap ledger entries"
  ON public.ktap_ledger_entries FOR SELECT
  USING (auth.uid() = user_id);
REVOKE INSERT, UPDATE, DELETE ON public.ktap_ledger_entries FROM anon, authenticated;

CREATE INDEX IF NOT EXISTS idx_ktap_ledger_user ON public.ktap_ledger_entries(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ktap_ledger_ref ON public.ktap_ledger_entries(ktap_reference);
CREATE INDEX IF NOT EXISTS idx_ktap_ledger_card ON public.ktap_ledger_entries(ktap_card_id, created_at DESC);

-- 5. Extend durable webhook_events inbox
ALTER TABLE IF EXISTS public.webhook_events
  ADD COLUMN IF NOT EXISTS delivery_id VARCHAR(128),
  ADD COLUMN IF NOT EXISTS verification_status VARCHAR(24) NOT NULL DEFAULT 'VERIFIED',
  ADD COLUMN IF NOT EXISTS processing_status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
  ADD COLUMN IF NOT EXISTS retry_count INT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS last_error TEXT,
  ADD COLUMN IF NOT EXISTS raw_timestamp BIGINT,
  ADD COLUMN IF NOT EXISTS event_created_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  ADD COLUMN IF NOT EXISTS processed_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_webhook_events_proc_status ON public.webhook_events(processing_status, received_at DESC);
CREATE INDEX IF NOT EXISTS idx_webhook_events_type ON public.webhook_events(event_type, received_at DESC);

-- 6. Card Top-Up & Unload Idempotent Operations Table
CREATE TABLE IF NOT EXISTS public.card_topup_operations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  card_id UUID,
  ktap_card_id VARCHAR(128) NOT NULL,
  direction VARCHAR(16) NOT NULL DEFAULT 'TOPUP' CHECK (direction IN ('TOPUP', 'UNLOAD')),
  amount_requested_usd NUMERIC(18,2) NOT NULL CHECK (amount_requested_usd > 0),
  credited_usd NUMERIC(18,4),
  provider_fee_usd NUMERIC(18,4) NOT NULL DEFAULT 0,
  idempotency_key VARCHAR(128) UNIQUE NOT NULL,
  operation_status VARCHAR(24) NOT NULL DEFAULT 'PENDING'
    CHECK (operation_status IN ('PENDING', 'AMBIGUOUS', 'CONFIRMED', 'REVERSED', 'FAILED')),
  provider_error_code VARCHAR(64),
  provider_result JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  confirmed_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.card_topup_operations ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users view own card topup operations" ON public.card_topup_operations;
CREATE POLICY "Users view own card topup operations"
  ON public.card_topup_operations FOR SELECT
  USING (auth.uid() = user_id);
REVOKE INSERT, UPDATE, DELETE ON public.card_topup_operations FROM anon, authenticated;

CREATE INDEX IF NOT EXISTS idx_topup_ops_user ON public.card_topup_operations(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_topup_ops_status ON public.card_topup_operations(operation_status, created_at DESC);

-- 7. 3-D Secure Challenge Queue & Decisions Table
CREATE TABLE IF NOT EXISTS public.card_3ds_challenges (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  challenge_code VARCHAR(128) NOT NULL,
  event_id VARCHAR(128) UNIQUE NOT NULL,
  card_id UUID,
  ktap_card_id VARCHAR(128) NOT NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  partner_ref VARCHAR(128),
  merchant TEXT NOT NULL DEFAULT 'Online Merchant',
  merchant_country VARCHAR(8),
  amount NUMERIC(18,4) NOT NULL DEFAULT 0,
  currency VARCHAR(12) NOT NULL DEFAULT 'USD',
  auto_approved BOOLEAN NOT NULL DEFAULT FALSE,
  decision VARCHAR(24) NOT NULL DEFAULT 'PENDING'
    CHECK (decision IN ('PENDING', 'APPROVED', 'DECLINED', 'EXPIRED', 'AUTO_APPROVED')),
  provider_response JSONB,
  occurred_at TIMESTAMPTZ,
  responded_at TIMESTAMPTZ,
  expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '5 minutes'),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.card_3ds_challenges ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users view own 3ds challenges" ON public.card_3ds_challenges;
CREATE POLICY "Users view own 3ds challenges"
  ON public.card_3ds_challenges FOR SELECT
  USING (auth.uid() = user_id);
REVOKE INSERT, UPDATE, DELETE ON public.card_3ds_challenges FROM anon, authenticated;

CREATE INDEX IF NOT EXISTS idx_3ds_user_pending ON public.card_3ds_challenges(user_id, decision, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_3ds_ktap_card ON public.card_3ds_challenges(ktap_card_id, created_at DESC);

-- 8. KTAP Webhook Registrations & Reconciliation Audits
CREATE TABLE IF NOT EXISTS public.ktap_webhook_registrations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  webhook_url TEXT NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  last_registered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_event_received_at TIMESTAMPTZ,
  provider_updated_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS public.ktap_reconciliation_runs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  status VARCHAR(24) NOT NULL DEFAULT 'COMPLETED',
  float_balance_usd NUMERIC(18,4),
  float_available_usd NUMERIC(18,4),
  float_limit_usd NUMERIC(18,4),
  cards_total INT,
  cards_active INT,
  cards_limit INT,
  discrepancies_found INT NOT NULL DEFAULT 0,
  backfilled_events INT NOT NULL DEFAULT 0,
  summary JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.ktap_discrepancies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  run_id UUID REFERENCES public.ktap_reconciliation_runs(id) ON DELETE CASCADE,
  discrepancy_type VARCHAR(48) NOT NULL,
  severity VARCHAR(16) NOT NULL DEFAULT 'MEDIUM' CHECK (severity IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
  ktap_card_id VARCHAR(128),
  ktap_tx_id VARCHAR(128),
  idempotency_key VARCHAR(128),
  description TEXT NOT NULL,
  provider_data JSONB DEFAULT '{}'::jsonb,
  local_data JSONB DEFAULT '{}'::jsonb,
  resolved BOOLEAN NOT NULL DEFAULT FALSE,
  resolved_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ktap_discrepancies_open ON public.ktap_discrepancies(resolved, created_at DESC);

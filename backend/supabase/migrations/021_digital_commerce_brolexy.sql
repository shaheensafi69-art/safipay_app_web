-- ============================================================================
-- Migration 021: SafiPay x Brolexy Multi-Provider Digital Commerce Schema
-- Target DB: SafiPay x Brolexy (oosbsewjmxguzdsvszkx)
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Digital Providers Registry (Multi-Provider Architecture)
CREATE TABLE IF NOT EXISTS public.digital_providers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  slug text NOT NULL UNIQUE,
  name text NOT NULL,
  enabled boolean NOT NULL DEFAULT false,
  config_ref text NOT NULL DEFAULT 'env:BROLEXY',
  supported_capabilities jsonb NOT NULL DEFAULT '{"supportsRefund":false,"supportsWebhook":false,"supportsLiveStockCheck":true}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Seed Brolexy provider descriptor ONLY (disabled until live keys + sandbox pass)
INSERT INTO public.digital_providers (slug, name, enabled, config_ref, supported_capabilities)
VALUES (
  'brolexy',
  'Brolexy Digital & Gaming Cards',
  false,
  'env:BROLEXY',
  '{"supportsRefund":false,"supportsWebhook":false,"supportsLiveStockCheck":true,"supportsGetOrder":true}'::jsonb
)
ON CONFLICT (slug) DO NOTHING;

-- 2. Provider Commercial Accounts (Observed Balance + Local Atomic Reservation)
CREATE TABLE IF NOT EXISTS public.digital_provider_accounts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider_id uuid NOT NULL REFERENCES public.digital_providers(id) ON DELETE RESTRICT,
  environment text NOT NULL CHECK (environment IN ('development', 'production')),
  external_account_id text NOT NULL,
  currency text NOT NULL DEFAULT 'USD',
  reported_balance numeric(24, 8) NOT NULL DEFAULT 0 CHECK (reported_balance >= 0),
  provider_status text NOT NULL DEFAULT 'UNKNOWN',
  observed_at timestamptz,
  local_reserved_amount numeric(24, 8) NOT NULL DEFAULT 0 CHECK (local_reserved_amount >= 0),
  low_balance_threshold numeric(24, 8) NOT NULL DEFAULT 50,
  safety_buffer numeric(24, 8) NOT NULL DEFAULT 10,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider_id, environment, external_account_id)
);

-- 3. Categories & Brands
CREATE TABLE IF NOT EXISTS public.digital_categories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  slug text NOT NULL UNIQUE,
  name text NOT NULL,
  icon_ref text,
  localized_metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  visible boolean NOT NULL DEFAULT true,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.digital_brands (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  slug text NOT NULL UNIQUE,
  name text NOT NULL,
  image_ref text,
  localized_metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  visible boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 4. Canonical Digital Products (Public-Safe Metadata)
CREATE TABLE IF NOT EXISTS public.digital_products (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  category_id uuid REFERENCES public.digital_categories(id) ON DELETE SET NULL,
  brand_id uuid REFERENCES public.digital_brands(id) ON DELETE SET NULL,
  product_type text NOT NULL DEFAULT 'GIFT_CARD',
  redemption_region text NOT NULL DEFAULT 'GLOBAL',
  face_value numeric(24, 8),
  face_currency text,
  localized_description jsonb NOT NULL DEFAULT '{}'::jsonb,
  image_ref text,
  enabled boolean NOT NULL DEFAULT false,
  restrictions_verified boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 5. Provider Offers (Wholesale Pricing + Live Stock + Stale TTL Tracking)
CREATE TABLE IF NOT EXISTS public.digital_provider_offers (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id uuid NOT NULL REFERENCES public.digital_products(id) ON DELETE RESTRICT,
  provider_id uuid NOT NULL REFERENCES public.digital_providers(id) ON DELETE RESTRICT,
  environment text NOT NULL CHECK (environment IN ('development', 'production')),
  external_product_id text NOT NULL,
  raw_category text,
  raw_region text,
  raw_name text NOT NULL,
  wholesale_price numeric(24, 8) NOT NULL CHECK (wholesale_price > 0),
  wholesale_currency text NOT NULL DEFAULT 'USD',
  provider_stock integer NOT NULL DEFAULT 0 CHECK (provider_stock >= 0),
  last_verified_at timestamptz NOT NULL DEFAULT now(),
  catalog_generation bigint NOT NULL DEFAULT 1,
  enabled boolean NOT NULL DEFAULT true,
  quarantined boolean NOT NULL DEFAULT false,
  quarantine_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider_id, environment, external_product_id)
);

-- 6. Versioned Pricing Rules (Global / Category / Brand / Product / Offer)
CREATE TABLE IF NOT EXISTS public.digital_pricing_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  scope text NOT NULL CHECK (scope IN ('global', 'category', 'brand', 'product', 'offer')),
  scope_id text,
  display_currency text NOT NULL DEFAULT 'USD',
  markup_bps integer NOT NULL DEFAULT 300 CHECK (markup_bps >= 0),
  fixed_fee_minor bigint NOT NULL DEFAULT 0 CHECK (fixed_fee_minor >= 0),
  min_margin_minor bigint NOT NULL DEFAULT 0 CHECK (min_margin_minor >= 0),
  max_price_minor bigint CHECK (max_price_minor IS NULL OR max_price_minor > 0),
  priority integer NOT NULL DEFAULT 100,
  effective_from timestamptz NOT NULL DEFAULT now(),
  effective_until timestamptz,
  enabled boolean NOT NULL DEFAULT true,
  version integer NOT NULL DEFAULT 1,
  audit_actor text NOT NULL DEFAULT 'system',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- Default global pricing rule (3.00% markup, 0 fixed fee)
INSERT INTO public.digital_pricing_rules (scope, scope_id, display_currency, markup_bps, fixed_fee_minor, min_margin_minor, priority, enabled, version, audit_actor)
SELECT 'global', NULL, 'USD', 300, 0, 10, 10, true, 1, 'migration_021'
WHERE NOT EXISTS (SELECT 1 FROM public.digital_pricing_rules WHERE scope = 'global' AND enabled = true);

-- 7. Single-Use Quotes (Owner-Scoped + TTL)
CREATE TABLE IF NOT EXISTS public.digital_quotes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  offer_id uuid NOT NULL REFERENCES public.digital_provider_offers(id) ON DELETE RESTRICT,
  quantity integer NOT NULL CHECK (quantity > 0),
  funding_wallet_id text NOT NULL,
  wallet_currency text NOT NULL DEFAULT 'USD',
  wholesale_cost_snapshot numeric(24, 8) NOT NULL CHECK (wholesale_cost_snapshot > 0),
  cost_currency text NOT NULL DEFAULT 'USD',
  fx_rate numeric(24, 8) NOT NULL DEFAULT 1 CHECK (fx_rate > 0),
  fx_source text NOT NULL DEFAULT 'USD_PARITY',
  fx_observed_at timestamptz NOT NULL DEFAULT now(),
  price_rule_version integer NOT NULL DEFAULT 1,
  fee_minor bigint NOT NULL DEFAULT 0 CHECK (fee_minor >= 0),
  total_minor bigint NOT NULL CHECK (total_minor > 0),
  expires_at timestamptz NOT NULL,
  consumed_order_id uuid,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 8. Digital Orders (Strict Idempotency + State Machine)
CREATE TABLE IF NOT EXISTS public.digital_orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  quote_id uuid NOT NULL UNIQUE REFERENCES public.digital_quotes(id) ON DELETE RESTRICT,
  wallet_id text NOT NULL,
  idempotency_key text NOT NULL,
  request_hash text NOT NULL,
  state text NOT NULL CHECK (state IN (
    'QUOTED', 'HELD', 'QUEUED', 'DISPATCHING', 'PROVIDER_PENDING',
    'UNKNOWN', 'FULFILLED_PENDING_CAPTURE', 'COMPLETED',
    'FAILED_RELEASED', 'MANUAL_REVIEW', 'REFUNDED'
  )),
  quantity integer NOT NULL CHECK (quantity > 0),
  wallet_currency text NOT NULL DEFAULT 'USD',
  sale_total_minor bigint NOT NULL CHECK (sale_total_minor > 0),
  estimated_cost numeric(24, 8) NOT NULL CHECK (estimated_cost > 0),
  actual_cost numeric(24, 8),
  actual_cost_currency text,
  fx_rate numeric(24, 8) NOT NULL DEFAULT 1,
  profit_status text NOT NULL DEFAULT 'ESTIMATED' CHECK (profit_status IN ('ESTIMATED', 'CONFIRMED', 'DISPUTED')),
  hold_id text,
  capture_tx_id text UNIQUE,
  release_tx_id text UNIQUE,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, idempotency_key)
);

-- 9. Order Attempts (Single Active/Unknown Attempt Guard + Exact ReferenceID)
CREATE TABLE IF NOT EXISTS public.digital_order_attempts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.digital_orders(id) ON DELETE RESTRICT,
  provider_id uuid NOT NULL REFERENCES public.digital_providers(id) ON DELETE RESTRICT,
  provider_account_id uuid NOT NULL REFERENCES public.digital_provider_accounts(id) ON DELETE RESTRICT,
  environment text NOT NULL CHECK (environment IN ('development', 'production')),
  external_product_id text NOT NULL,
  reference_id text NOT NULL CHECK (length(reference_id) <= 64 AND reference_id ~ '^[A-Za-z0-9_-]+$'),
  attempt_no integer NOT NULL CHECK (attempt_no > 0),
  provider_order_id text,
  status text NOT NULL CHECK (status IN ('DISPATCHING', 'PROVIDER_PENDING', 'UNKNOWN', 'SUCCESS', 'FAILED_CONFIRMED', 'MANUAL_REVIEW')),
  dispatch_started_at timestamptz NOT NULL DEFAULT now(),
  checked_at timestamptz,
  last_error_code text,
  response_fingerprint text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider_id, environment, reference_id),
  UNIQUE (order_id, attempt_no)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_digital_order_attempts_provider_order
  ON public.digital_order_attempts (provider_id, environment, provider_order_id)
  WHERE provider_order_id IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_digital_order_single_active_attempt
  ON public.digital_order_attempts (order_id)
  WHERE status IN ('DISPATCHING', 'PROVIDER_PENDING', 'UNKNOWN');

-- 10. Encrypted Deliverables (AES-256-GCM AEAD — Never Exposed to Client RLS)
CREATE TABLE IF NOT EXISTS public.digital_deliverables (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.digital_orders(id) ON DELETE RESTRICT,
  attempt_id uuid NOT NULL REFERENCES public.digital_order_attempts(id) ON DELETE RESTRICT,
  pin_index integer NOT NULL CHECK (pin_index >= 0),
  encrypted_payload text NOT NULL,
  nonce text NOT NULL,
  auth_tag text NOT NULL,
  key_version text NOT NULL DEFAULT 'v1',
  created_at timestamptz NOT NULL DEFAULT now(),
  revealed_at timestamptz,
  UNIQUE (attempt_id, pin_index)
);

-- 11. Async Worker Outbox / Recovery Jobs
CREATE TABLE IF NOT EXISTS public.digital_jobs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_type text NOT NULL,
  aggregate_id uuid NOT NULL,
  dedupe_key text NOT NULL UNIQUE,
  state text NOT NULL DEFAULT 'PENDING' CHECK (state IN ('PENDING', 'RUNNING', 'COMPLETED', 'FAILED', 'DEAD_LETTER')),
  run_after timestamptz NOT NULL DEFAULT now(),
  lease_until timestamptz,
  tries integer NOT NULL DEFAULT 0,
  last_error_code text,
  payload jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 12. Provider Reconciliation
CREATE TABLE IF NOT EXISTS public.digital_reconciliation (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider_account_id uuid NOT NULL REFERENCES public.digital_provider_accounts(id) ON DELETE RESTRICT,
  period_start timestamptz NOT NULL,
  period_end timestamptz NOT NULL,
  opening_balance numeric(24, 8) NOT NULL,
  closing_balance numeric(24, 8) NOT NULL,
  observed_at timestamptz NOT NULL DEFAULT now(),
  known_funding numeric(24, 8) NOT NULL DEFAULT 0,
  known_debits numeric(24, 8) NOT NULL DEFAULT 0,
  unknown_delta numeric(24, 8) NOT NULL DEFAULT 0,
  data_source text NOT NULL DEFAULT 'API_OBSERVED',
  review_state text NOT NULL DEFAULT 'PENDING' CHECK (review_state IN ('PENDING', 'APPROVED', 'DISCREPANCY')),
  reviewed_by text,
  notes text,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 13. Append-Only Audit Events & Sync Runs
CREATE TABLE IF NOT EXISTS public.digital_audit_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor text NOT NULL,
  action text NOT NULL,
  entity_type text NOT NULL,
  entity_id text,
  sanitized_metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.digital_sync_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider_id uuid NOT NULL REFERENCES public.digital_providers(id) ON DELETE RESTRICT,
  environment text NOT NULL CHECK (environment IN ('development', 'production')),
  sync_type text NOT NULL CHECK (sync_type IN ('ACCOUNTS', 'CATALOG')),
  status text NOT NULL CHECK (status IN ('RUNNING', 'SUCCEEDED', 'FAILED')),
  items_processed integer NOT NULL DEFAULT 0,
  failure_count integer NOT NULL DEFAULT 0,
  error_message text,
  started_at timestamptz NOT NULL DEFAULT now(),
  finished_at timestamptz
);

-- Performance Indexes
CREATE INDEX IF NOT EXISTS idx_digital_orders_user_created ON public.digital_orders (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_digital_orders_state_updated ON public.digital_orders (state, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_digital_attempts_status_checked ON public.digital_order_attempts (status, checked_at);
CREATE INDEX IF NOT EXISTS idx_digital_offers_product_enabled ON public.digital_provider_offers (product_id, enabled);
CREATE INDEX IF NOT EXISTS idx_digital_offers_provider_verified ON public.digital_provider_offers (provider_id, environment, last_verified_at);
CREATE INDEX IF NOT EXISTS idx_digital_jobs_state_run_after ON public.digital_jobs (state, run_after);

-- Atomic Job Claim Helper (FOR UPDATE SKIP LOCKED)
CREATE OR REPLACE FUNCTION public.claim_digital_job(p_lease_seconds integer DEFAULT 180)
RETURNS SETOF public.digital_jobs
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  RETURN QUERY
  WITH next_job AS (
    SELECT id
    FROM public.digital_jobs
    WHERE (state = 'PENDING' AND run_after <= now())
       OR (state = 'RUNNING' AND lease_until < now())
    ORDER BY run_after ASC
    FOR UPDATE SKIP LOCKED
    LIMIT 1
  )
  UPDATE public.digital_jobs j
  SET state = 'RUNNING',
      lease_until = now() + make_interval(secs => p_lease_seconds),
      tries = j.tries + 1,
      updated_at = now()
  FROM next_job
  WHERE j.id = next_job.id
  RETURNING j.*;
END;
$$;

-- Strict Row-Level Security (RLS)
ALTER TABLE public.digital_providers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_provider_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_brands ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_provider_offers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_pricing_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_quotes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_order_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_deliverables ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_reconciliation ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_audit_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_sync_runs ENABLE ROW LEVEL SECURITY;

-- Public-safe read policies for enabled catalog ONLY (no wholesale cost or provider balance!)
CREATE POLICY "Public read visible categories" ON public.digital_categories
  FOR SELECT USING (visible = true);
CREATE POLICY "Public read visible brands" ON public.digital_brands
  FOR SELECT USING (visible = true);
CREATE POLICY "Public read enabled products" ON public.digital_products
  FOR SELECT USING (enabled = true);

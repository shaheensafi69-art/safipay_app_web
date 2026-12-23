-- ============================================================================
-- Migration 022: Replace Brolexy with Bitrefill v2 Multi-Provider Extensions
-- Target DB: SafiPay Digital Commerce (oosbsewjmxguzdsvszkx)
-- ============================================================================

-- 1. Remove Brolexy provider descriptor (and any empty sync runs) & register Bitrefill v2 (disabled by default)
DELETE FROM public.digital_sync_runs
WHERE provider_id IN (SELECT id FROM public.digital_providers WHERE slug = 'brolexy');
DELETE FROM public.digital_providers WHERE slug = 'brolexy';

INSERT INTO public.digital_providers (slug, name, enabled, config_ref, supported_capabilities)
VALUES (
  'bitrefill',
  'Bitrefill Global Gift Cards, Mobile Refills & eSIMs (v2)',
  false,
  'env:BITREFILL',
  '{"supportsGiftCards":true,"supportsPhoneRefills":true,"supportsEsim":true,"supportsInvoicePayFlow":true,"supportsWebhook":true,"supportsTestProducts":true,"supportsRefund":false}'::jsonb
)
ON CONFLICT (slug) DO UPDATE SET
  name = excluded.name,
  config_ref = excluded.config_ref,
  supported_capabilities = excluded.supported_capabilities,
  updated_at = now();

-- 2. Packages / Denominations (Fixed packages & variable min/max/step)
CREATE TABLE IF NOT EXISTS public.digital_provider_packages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  offer_id uuid NOT NULL REFERENCES public.digital_provider_offers(id) ON DELETE CASCADE,
  external_package_id text NOT NULL,
  face_value numeric(24, 8),
  face_currency text,
  min_value numeric(24, 8),
  max_value numeric(24, 8),
  step_value numeric(24, 8),
  is_variable boolean NOT NULL DEFAULT false,
  active boolean NOT NULL DEFAULT true,
  last_synced_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (offer_id, external_package_id)
);

-- 3. Two-Phase Bitrefill Invoices (create -> verify -> pay)
CREATE TABLE IF NOT EXISTS public.digital_provider_invoices (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid REFERENCES public.digital_orders(id) ON DELETE RESTRICT,
  quote_id uuid REFERENCES public.digital_quotes(id) ON DELETE RESTRICT,
  provider_id uuid NOT NULL REFERENCES public.digital_providers(id) ON DELETE RESTRICT,
  environment text NOT NULL CHECK (environment IN ('development', 'production')),
  external_invoice_id text NOT NULL,
  kind text NOT NULL DEFAULT 'gift_card',
  state_raw text NOT NULL DEFAULT 'unpaid',
  state_normalized text NOT NULL DEFAULT 'UNPAID',
  payment_amount numeric(24, 8),
  payment_currency text,
  expires_at timestamptz,
  verified_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider_id, environment, external_invoice_id)
);

-- 4. Webhook Inbox (5s ACK + Idempotent Dedup; never mutates balance directly)
CREATE TABLE IF NOT EXISTS public.digital_webhook_inbox (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider_slug text NOT NULL DEFAULT 'bitrefill',
  upstream_event_id text,
  body_hash text NOT NULL,
  event_type text,
  external_invoice_id text,
  processing_state text NOT NULL DEFAULT 'PENDING' CHECK (processing_state IN ('PENDING', 'VERIFIED', 'IGNORED', 'FAILED')),
  sanitized_summary jsonb NOT NULL DEFAULT '{}'::jsonb,
  received_at timestamptz NOT NULL DEFAULT now(),
  processed_at timestamptz,
  UNIQUE (provider_slug, body_hash)
);

-- 5. Country & Territory Policies (Default deny unknown)
CREATE TABLE IF NOT EXISTS public.digital_country_policies (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  provider_id uuid NOT NULL REFERENCES public.digital_providers(id) ON DELETE CASCADE,
  customer_country text NOT NULL,
  destination_country text NOT NULL,
  product_kind text,
  decision text NOT NULL DEFAULT 'DENY' CHECK (decision IN ('ALLOW', 'DENY')),
  approved_by text,
  evidence_ref text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider_id, customer_country, destination_country, product_kind)
);

-- 6. Customer eSIMs Registry
CREATE TABLE IF NOT EXISTS public.digital_customer_esims (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  order_id uuid REFERENCES public.digital_orders(id) ON DELETE RESTRICT,
  external_esim_id text NOT NULL,
  iccid_encrypted text,
  status text NOT NULL DEFAULT 'ACTIVE',
  last_synced_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, external_esim_id)
);

ALTER TABLE public.digital_provider_packages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_provider_invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_webhook_inbox ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_country_policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.digital_customer_esims ENABLE ROW LEVEL SECURITY;

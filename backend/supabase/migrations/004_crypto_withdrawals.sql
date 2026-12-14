-- ==============================================================================
-- SAFIPAY CRYPTO WITHDRAWAL / ON-CHAIN SEND ENGINE
-- Migration: 004_crypto_withdrawals.sql
-- Adds crypto_withdrawals table, withdrawal fee rules, strict RLS, and
-- ACID-compliant PL/pgSQL RPCs for customer withdrawals & admin settlement.
-- ==============================================================================

ALTER TABLE IF EXISTS public.platform_settings
  ADD COLUMN IF NOT EXISTS crypto_withdrawal_fee_percent NUMERIC(5,2) NOT NULL DEFAULT 0.50,
  ADD COLUMN IF NOT EXISTS crypto_withdrawal_network_fee_trc20 NUMERIC(10,2) NOT NULL DEFAULT 1.00,
  ADD COLUMN IF NOT EXISTS crypto_withdrawal_network_fee_bep20 NUMERIC(10,2) NOT NULL DEFAULT 0.50,
  ADD COLUMN IF NOT EXISTS crypto_withdrawal_network_fee_erc20 NUMERIC(10,2) NOT NULL DEFAULT 5.00;

CREATE TABLE IF NOT EXISTS public.crypto_withdrawals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  asset_code VARCHAR(10) NOT NULL CHECK (asset_code IN ('USDT', 'USDC')),
  network VARCHAR(20) NOT NULL CHECK (network IN ('TRC20', 'BEP20', 'ERC20')),
  destination_address TEXT NOT NULL,
  gross_amount_usd NUMERIC(18,4) NOT NULL CHECK (gross_amount_usd >= 10),
  network_fee_usd NUMERIC(18,4) NOT NULL DEFAULT 1.0000 CHECK (network_fee_usd >= 0),
  safipay_fee_usd NUMERIC(18,4) NOT NULL DEFAULT 0.0000 CHECK (safipay_fee_usd >= 0),
  net_crypto_sent NUMERIC(18,4) NOT NULL CHECK (net_crypto_sent > 0),
  reference_code VARCHAR(40) UNIQUE NOT NULL,
  idempotency_key VARCHAR(128) UNIQUE NOT NULL,
  tx_hash VARCHAR(128),
  status VARCHAR(20) NOT NULL DEFAULT 'PENDING'
    CHECK (status IN ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED', 'CANCELLED')),
  note TEXT,
  admin_notes TEXT,
  reviewed_by UUID,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_crypto_withdrawals_user_id
  ON public.crypto_withdrawals(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_crypto_withdrawals_status
  ON public.crypto_withdrawals(status, created_at DESC);

ALTER TABLE public.crypto_withdrawals ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Users can view own crypto withdrawals"
  ON public.crypto_withdrawals
  FOR SELECT
  USING (auth.uid() = user_id);

REVOKE INSERT, UPDATE, DELETE ON public.crypto_withdrawals FROM anon, authenticated;

-- Atomic customer crypto withdrawal RPC
CREATE OR REPLACE FUNCTION public.request_crypto_withdrawal(
  p_asset_code TEXT,
  p_network TEXT,
  p_destination_address TEXT,
  p_gross_amount_usd NUMERIC,
  p_note TEXT DEFAULT NULL,
  p_idempotency_key TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_asset TEXT := UPPER(TRIM(COALESCE(p_asset_code, '')));
  v_net TEXT := UPPER(TRIM(COALESCE(p_network, '')));
  v_addr TEXT := TRIM(COALESCE(p_destination_address, ''));
  v_idem TEXT := COALESCE(NULLIF(TRIM(p_idempotency_key), ''), gen_random_uuid()::TEXT);
  v_existing RECORD;
  v_settings RECORD;
  v_wallet RECORD;
  v_frozen BOOLEAN := FALSE;
  v_net_fee NUMERIC(18,4);
  v_min_amt NUMERIC(18,4);
  v_fee_pct NUMERIC(10,4);
  v_safipay_fee NUMERIC(18,4);
  v_net_sent NUMERIC(18,4);
  v_ref TEXT;
  v_tx_id UUID := gen_random_uuid();
  v_wd_id UUID := gen_random_uuid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthorized: valid authenticated session required.';
  END IF;

  -- Idempotency guard
  SELECT * INTO v_existing
  FROM public.crypto_withdrawals
  WHERE idempotency_key = v_idem AND user_id = v_uid;

  IF FOUND THEN
    RETURN jsonb_build_object(
      'id', v_existing.id,
      'reference_code', v_existing.reference_code,
      'asset_code', v_existing.asset_code,
      'network', v_existing.network,
      'destination_address', v_existing.destination_address,
      'gross_amount_usd', v_existing.gross_amount_usd,
      'network_fee_usd', v_existing.network_fee_usd,
      'safipay_fee_usd', v_existing.safipay_fee_usd,
      'net_crypto_sent', v_existing.net_crypto_sent,
      'status', v_existing.status,
      'idempotent_replay', TRUE
    );
  END IF;

  IF v_asset NOT IN ('USDT', 'USDC') THEN
    RAISE EXCEPTION 'Unsupported crypto asset. Choose USDT or USDC.';
  END IF;

  IF v_net NOT IN ('TRC20', 'BEP20', 'ERC20') THEN
    RAISE EXCEPTION 'Unsupported blockchain network. Choose TRC20, BEP20, or ERC20.';
  END IF;

  IF v_net = 'TRC20' AND v_addr !~ '^T[1-9A-HJ-NP-Za-km-z]{33}$' THEN
    RAISE EXCEPTION 'Invalid TRON (TRC20) wallet address. Address must start with T and be 34 characters.';
  END IF;

  IF v_net IN ('BEP20', 'ERC20') AND v_addr !~ '^0x[a-fA-F0-9]{40}$' THEN
    RAISE EXCEPTION 'Invalid EVM (% ) wallet address. Expected 0x followed by 40 hex characters.', v_net;
  END IF;

  SELECT COALESCE(is_blacklisted, FALSE) INTO v_frozen
  FROM public.profiles
  WHERE id = v_uid;
  IF COALESCE(v_frozen, FALSE) THEN
    RAISE EXCEPTION 'Account restricted. Please contact SafiPay Compliance.';
  END IF;

  SELECT * INTO v_settings FROM public.platform_settings WHERE id = 1;
  v_fee_pct := COALESCE(v_settings.crypto_withdrawal_fee_percent, 0.50);

  IF v_net = 'TRC20' THEN
    v_net_fee := COALESCE(v_settings.crypto_withdrawal_network_fee_trc20, 1.00);
    v_min_amt := 10.00;
  ELSIF v_net = 'BEP20' THEN
    v_net_fee := COALESCE(v_settings.crypto_withdrawal_network_fee_bep20, 0.50);
    v_min_amt := 10.00;
  ELSE
    v_net_fee := COALESCE(v_settings.crypto_withdrawal_network_fee_erc20, 5.00);
    v_min_amt := 25.00;
  END IF;

  IF p_gross_amount_usd IS NULL OR p_gross_amount_usd < v_min_amt THEN
    RAISE EXCEPTION 'Minimum % withdrawal on % is $%.', v_asset, v_net, v_min_amt;
  END IF;

  v_safipay_fee := ROUND((p_gross_amount_usd * (v_fee_pct / 100.0))::NUMERIC, 4);
  v_net_sent := ROUND((p_gross_amount_usd - v_net_fee - v_safipay_fee)::NUMERIC, 4);

  IF v_net_sent <= 0 THEN
    RAISE EXCEPTION 'Amount is too small after network and processing fees.';
  END IF;

  SELECT id, available_balance, status
  INTO v_wallet
  FROM public.wallets
  WHERE user_id = v_uid AND currency_code = 'USD'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Primary USD wallet not found.';
  END IF;

  IF v_wallet.status::TEXT <> 'ACTIVE' THEN
    RAISE EXCEPTION 'Your USD wallet is currently %. Transfers paused.', v_wallet.status;
  END IF;

  IF COALESCE(v_wallet.available_balance, 0) < p_gross_amount_usd THEN
    RAISE EXCEPTION 'Insufficient USD balance. Available: $%', ROUND(COALESCE(v_wallet.available_balance, 0), 2);
  END IF;

  UPDATE public.wallets
  SET available_balance = available_balance - p_gross_amount_usd,
      updated_at = NOW()
  WHERE id = v_wallet.id;

  v_ref := 'CW-' || UPPER(SUBSTRING(REPLACE(v_wd_id::TEXT, '-', '') FROM 1 FOR 10));

  INSERT INTO public.crypto_withdrawals (
    id, user_id, asset_code, network, destination_address,
    gross_amount_usd, network_fee_usd, safipay_fee_usd, net_crypto_sent,
    reference_code, idempotency_key, status, note
  ) VALUES (
    v_wd_id, v_uid, v_asset, v_net, v_addr,
    p_gross_amount_usd, v_net_fee, v_safipay_fee, v_net_sent,
    v_ref, v_idem, 'PENDING', NULLIF(TRIM(COALESCE(p_note, '')), '')
  );

  INSERT INTO public.transactions (
    id, idempotency_key, user_id, transaction_type, status,
    source_wallet_id, source_amount, source_currency,
    destination_amount, destination_currency,
    fee_amount, fee_currency, title, description, metadata
  ) VALUES (
    v_tx_id, v_idem, v_uid, 'WITHDRAWAL'::transaction_type_enum, 'PENDING'::transaction_status_enum,
    v_wallet.id, p_gross_amount_usd, 'USD',
    v_net_sent, v_asset,
    v_net_fee + v_safipay_fee, 'USD',
    'Send ' || v_asset || ' (' || v_net || ')',
    'To ' || SUBSTRING(v_addr FROM 1 FOR 8) || '...' || RIGHT(v_addr, 6),
    jsonb_build_object(
      'withdrawal_id', v_wd_id,
      'reference_code', v_ref,
      'asset_code', v_asset,
      'network', v_net,
      'destination_address', v_addr,
      'network_fee_usd', v_net_fee,
      'safipay_fee_usd', v_safipay_fee,
      'net_crypto_sent', v_net_sent,
      'note', NULLIF(TRIM(COALESCE(p_note, '')), '')
    )
  );

  INSERT INTO public.notifications (user_id, title, message, type)
  VALUES (
    v_uid,
    'Crypto Withdrawal Submitted',
    format('Sending %s %s via %s to %s...%s (Ref: %s).',
      ROUND(v_net_sent, 2), v_asset, v_net,
      LEFT(v_addr, 8), RIGHT(v_addr, 6), v_ref),
    'WITHDRAWAL'
  );

  RETURN jsonb_build_object(
    'id', v_wd_id,
    'reference_code', v_ref,
    'asset_code', v_asset,
    'network', v_net,
    'destination_address', v_addr,
    'gross_amount_usd', p_gross_amount_usd,
    'network_fee_usd', v_net_fee,
    'safipay_fee_usd', v_safipay_fee,
    'net_crypto_sent', v_net_sent,
    'status', 'PENDING',
    'new_balance_usd', ROUND((v_wallet.available_balance - p_gross_amount_usd)::NUMERIC, 2)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.request_crypto_withdrawal(TEXT, TEXT, TEXT, NUMERIC, TEXT, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.request_crypto_withdrawal(TEXT, TEXT, TEXT, NUMERIC, TEXT, TEXT) TO authenticated;

-- Admin atomic settlement or failure-refund RPC (service_role only)
CREATE OR REPLACE FUNCTION public.admin_resolve_crypto_withdrawal(
  p_withdrawal_id UUID,
  p_decision TEXT,
  p_tx_hash TEXT DEFAULT NULL,
  p_admin_notes TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_wd RECORD;
  v_dec TEXT := UPPER(TRIM(COALESCE(p_decision, '')));
BEGIN
  IF v_dec NOT IN ('COMPLETED', 'FAILED', 'CANCELLED', 'PROCESSING') THEN
    RAISE EXCEPTION 'Invalid withdrawal resolution status.';
  END IF;

  SELECT * INTO v_wd
  FROM public.crypto_withdrawals
  WHERE id = p_withdrawal_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Withdrawal not found.';
  END IF;

  IF v_wd.status IN ('COMPLETED', 'FAILED', 'CANCELLED') THEN
    RAISE EXCEPTION 'Withdrawal already finalized as %.', v_wd.status;
  END IF;

  IF v_dec IN ('FAILED', 'CANCELLED') THEN
    UPDATE public.wallets
    SET available_balance = available_balance + v_wd.gross_amount_usd,
        updated_at = NOW()
    WHERE user_id = v_wd.user_id AND currency_code = 'USD';
  END IF;

  UPDATE public.crypto_withdrawals
  SET status = v_dec,
      tx_hash = COALESCE(NULLIF(TRIM(p_tx_hash), ''), tx_hash),
      admin_notes = COALESCE(NULLIF(TRIM(p_admin_notes), ''), admin_notes),
      completed_at = CASE WHEN v_dec IN ('COMPLETED', 'FAILED', 'CANCELLED') THEN NOW() ELSE completed_at END
  WHERE id = p_withdrawal_id;

  UPDATE public.transactions
  SET status = v_dec::transaction_status_enum,
      completed_at = CASE WHEN v_dec IN ('COMPLETED', 'FAILED', 'CANCELLED') THEN NOW() ELSE completed_at END,
      metadata = COALESCE(metadata, '{}'::jsonb) || jsonb_build_object(
        'tx_hash', COALESCE(NULLIF(TRIM(p_tx_hash), ''), ''),
        'admin_notes', COALESCE(NULLIF(TRIM(p_admin_notes), ''), '')
      )
  WHERE idempotency_key = v_wd.idempotency_key;

  INSERT INTO public.notifications (user_id, title, message, type)
  VALUES (
    v_wd.user_id,
    CASE WHEN v_dec = 'COMPLETED' THEN 'Crypto Withdrawal Sent' ELSE 'Crypto Withdrawal Update' END,
    CASE
      WHEN v_dec = 'COMPLETED' THEN format('Your %s %s transfer (%s) was broadcast cleanly.', ROUND(v_wd.net_crypto_sent, 2), v_wd.asset_code, v_wd.reference_code)
      WHEN v_dec IN ('FAILED', 'CANCELLED') THEN format('Your withdrawal %s was %s and $%s was refunded to your USD wallet.', v_wd.reference_code, LOWER(v_dec), ROUND(v_wd.gross_amount_usd, 2))
      ELSE format('Your crypto withdrawal %s is now processing.', v_wd.reference_code)
    END,
    'WITHDRAWAL'
  );

  RETURN jsonb_build_object(
    'ok', TRUE,
    'id', v_wd.id,
    'status', v_dec,
    'refunded', v_dec IN ('FAILED', 'CANCELLED')
  );
END;
$$;

REVOKE ALL ON FUNCTION public.admin_resolve_crypto_withdrawal(UUID, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_resolve_crypto_withdrawal(UUID, TEXT, TEXT, TEXT) TO service_role;

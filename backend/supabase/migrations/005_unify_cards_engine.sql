-- ==============================================================================
-- SAFIPAY CARDS ENGINE UNIFICATION & STATUS ENUM FIX
-- Migration: 005_unify_cards_engine.sql
-- 1. Adds 'CLOSED' to card_status_enum so Admin CLOSE works on public.cards.
-- 2. Ensures virtual_cards & card_transactions tables exist with RLS.
-- 3. Adds customer_card_state_action RPC for Freeze / Unfreeze / Close parity.
-- ==============================================================================

ALTER TYPE public.card_status_enum ADD VALUE IF NOT EXISTS 'CLOSED';

CREATE TABLE IF NOT EXISTS public.virtual_cards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  ktap_card_id VARCHAR(128) UNIQUE,
  card_last4 CHAR(4) NOT NULL,
  expiry_month CHAR(2) NOT NULL,
  expiry_year CHAR(4) NOT NULL,
  card_label VARCHAR(80) NOT NULL DEFAULT 'SafiPay Platinum Visa',
  dedicated_crypto_deposit_address VARCHAR(128),
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
    CHECK (status IN ('ACTIVE', 'FROZEN', 'CLOSED')),
  accepted_60day_policy BOOLEAN NOT NULL DEFAULT TRUE,
  cumulative_60d_volume NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
  last_activity_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  alert_45d_sent BOOLEAN NOT NULL DEFAULT FALSE,
  alert_55d_sent BOOLEAN NOT NULL DEFAULT FALSE,
  issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  closed_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS public.card_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  card_id UUID REFERENCES public.virtual_cards(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  ktap_tx_id VARCHAR(128) UNIQUE,
  tx_type VARCHAR(30) NOT NULL,
  merchant_name TEXT,
  mcc VARCHAR(10),
  billing_amount_usd NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
  original_amount NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
  original_currency VARCHAR(10) DEFAULT 'USD',
  safipay_fee_usd NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
  status VARCHAR(20) NOT NULL DEFAULT 'COMPLETED',
  decline_reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.virtual_cards ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.card_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own virtual cards" ON public.virtual_cards;
CREATE POLICY "Users can view own virtual cards"
  ON public.virtual_cards FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can view own card transactions" ON public.card_transactions;
CREATE POLICY "Users can view own card transactions"
  ON public.card_transactions FOR SELECT
  USING (auth.uid() = user_id);

REVOKE INSERT, UPDATE, DELETE ON public.virtual_cards FROM anon, authenticated;
REVOKE INSERT, UPDATE, DELETE ON public.card_transactions FROM anon, authenticated;

-- Customer Freeze / Unfreeze / Close RPC supporting both `cards` and `virtual_cards`
CREATE OR REPLACE FUNCTION public.customer_card_state_action(
  p_card_id UUID,
  p_action TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_act TEXT := UPPER(TRIM(COALESCE(p_action, '')));
  v_vc RECORD;
  v_c RECORD;
  v_next TEXT;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;
  IF v_act NOT IN ('TOGGLE_FREEZE', 'FREEZE', 'UNFREEZE', 'CLOSE') THEN
    RAISE EXCEPTION 'Invalid card action';
  END IF;

  SELECT * INTO v_vc
  FROM public.virtual_cards
  WHERE id = p_card_id AND user_id = v_uid
  FOR UPDATE;

  IF FOUND THEN
    IF v_vc.status = 'CLOSED' THEN
      RAISE EXCEPTION 'Card is permanently closed.';
    END IF;
    v_next := CASE
      WHEN v_act = 'CLOSE' THEN 'CLOSED'
      WHEN v_act = 'FREEZE' THEN 'FROZEN'
      WHEN v_act = 'UNFREEZE' THEN 'ACTIVE'
      WHEN v_vc.status = 'FROZEN' THEN 'ACTIVE'
      ELSE 'FROZEN'
    END;
    UPDATE public.virtual_cards
    SET status = v_next,
        closed_at = CASE WHEN v_next = 'CLOSED' THEN NOW() ELSE closed_at END
    WHERE id = p_card_id;
    RETURN jsonb_build_object('ok', TRUE, 'cardId', p_card_id, 'status', v_next, 'table', 'virtual_cards');
  END IF;

  SELECT * INTO v_c
  FROM public.cards
  WHERE id = p_card_id AND user_id = v_uid
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Card not found for your account.';
  END IF;

  IF v_c.status::TEXT IN ('CLOSED', 'BLOCKED') THEN
    RAISE EXCEPTION 'Card is permanently closed.';
  END IF;

  v_next := CASE
    WHEN v_act = 'CLOSE' THEN 'CLOSED'
    WHEN v_act = 'FREEZE' THEN 'FROZEN'
    WHEN v_act = 'UNFREEZE' THEN 'ACTIVE'
    WHEN v_c.status::TEXT = 'FROZEN' THEN 'ACTIVE'
    ELSE 'FROZEN'
  END;

  UPDATE public.cards
  SET status = v_next::card_status_enum,
      updated_at = NOW()
  WHERE id = p_card_id;

  RETURN jsonb_build_object('ok', TRUE, 'cardId', p_card_id, 'status', v_next, 'table', 'cards');
END;
$$;

REVOKE ALL ON FUNCTION public.customer_card_state_action(UUID, TEXT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.customer_card_state_action(UUID, TEXT) TO authenticated;

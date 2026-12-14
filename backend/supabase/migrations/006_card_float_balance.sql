-- ==============================================================================
-- SAFIPAY CARD FLOAT BALANCE & LOAD/UNLOAD ACID RPC
-- Migration: 006_card_float_balance.sql
-- ==============================================================================

ALTER TABLE IF EXISTS public.cards
  ADD COLUMN IF NOT EXISTS card_balance_usd NUMERIC(18,4) NOT NULL DEFAULT 0.0000;

ALTER TABLE IF EXISTS public.virtual_cards
  ADD COLUMN IF NOT EXISTS card_balance_usd NUMERIC(18,4) NOT NULL DEFAULT 0.0000;

CREATE OR REPLACE FUNCTION public.customer_card_float_transfer(
  p_card_id UUID,
  p_direction TEXT, -- 'LOAD' | 'UNLOAD'
  p_amount_usd NUMERIC
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_dir TEXT := UPPER(TRIM(COALESCE(p_direction, '')));
  v_amt NUMERIC(18,4) := ROUND(COALESCE(p_amount_usd, 0)::NUMERIC, 4);
  v_wallet RECORD;
  v_last4 TEXT;
  v_card_bal NUMERIC(18,4);
  v_table TEXT := '';
  v_tx_id UUID := gen_random_uuid();
  v_idem TEXT := 'cf_' || gen_random_uuid()::TEXT;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;
  IF v_dir NOT IN ('LOAD', 'UNLOAD') THEN
    RAISE EXCEPTION 'Invalid float transfer direction.';
  END IF;
  IF v_amt <= 0 OR v_amt > 100000 THEN
    RAISE EXCEPTION 'Amount must be between $0.01 and $100,000.00.';
  END IF;

  -- Lock wallet
  SELECT id, available_balance, status
  INTO v_wallet
  FROM public.wallets
  WHERE user_id = v_uid AND currency_code = 'USD'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Primary USD wallet not found.';
  END IF;
  IF v_wallet.status::TEXT <> 'ACTIVE' THEN
    RAISE EXCEPTION 'USD wallet is %. Transfer paused.', v_wallet.status;
  END IF;

  -- Check virtual_cards first, then cards
  PERFORM 1 FROM public.virtual_cards WHERE id = p_card_id AND user_id = v_uid FOR UPDATE;
  IF FOUND THEN
    v_table := 'virtual_cards';
    SELECT card_last4, COALESCE(card_balance_usd, 0)
    INTO v_last4, v_card_bal
    FROM public.virtual_cards
    WHERE id = p_card_id AND status = 'ACTIVE';
  ELSE
    PERFORM 1 FROM public.cards WHERE id = p_card_id AND user_id = v_uid FOR UPDATE;
    IF FOUND THEN
      v_table := 'cards';
      SELECT last_four, COALESCE(card_balance_usd, 0)
      INTO v_last4, v_card_bal
      FROM public.cards
      WHERE id = p_card_id AND status::TEXT = 'ACTIVE';
    END IF;
  END IF;

  IF v_table = '' OR v_last4 IS NULL THEN
    RAISE EXCEPTION 'Active card not found for your account.';
  END IF;

  IF v_dir = 'LOAD' THEN
    IF COALESCE(v_wallet.available_balance, 0) < v_amt THEN
      RAISE EXCEPTION 'Insufficient USD wallet balance. Available: $%', ROUND(COALESCE(v_wallet.available_balance, 0), 2);
    END IF;

    UPDATE public.wallets
    SET available_balance = available_balance - v_amt, updated_at = NOW()
    WHERE id = v_wallet.id;

    IF v_table = 'virtual_cards' THEN
      UPDATE public.virtual_cards
      SET card_balance_usd = card_balance_usd + v_amt, last_activity_at = NOW()
      WHERE id = p_card_id;
    ELSE
      UPDATE public.cards
      SET card_balance_usd = card_balance_usd + v_amt, updated_at = NOW()
      WHERE id = p_card_id;
    END IF;

    INSERT INTO public.transactions (
      id, idempotency_key, user_id, transaction_type, status,
      source_wallet_id, source_amount, source_currency,
      destination_amount, destination_currency, fee_amount, fee_currency,
      title, description
    ) VALUES (
      v_tx_id, v_idem, v_uid, 'CARD_PURCHASE'::transaction_type_enum, 'COMPLETED'::transaction_status_enum,
      v_wallet.id, v_amt, 'USD', v_amt, 'USD', 0, 'USD',
      'Card Load •••• ' || v_last4, 'Instant zero-fee Ktap float top-up'
    );

    RETURN jsonb_build_object(
      'ok', TRUE,
      'direction', 'LOAD',
      'newWalletBalance', ROUND((v_wallet.available_balance - v_amt)::NUMERIC, 2),
      'newCardBalance', ROUND((v_card_bal + v_amt)::NUMERIC, 2)
    );
  ELSE
    IF v_card_bal < v_amt THEN
      RAISE EXCEPTION 'Insufficient card balance. Available on card: $%', ROUND(v_card_bal, 2);
    END IF;

    IF v_table = 'virtual_cards' THEN
      UPDATE public.virtual_cards
      SET card_balance_usd = card_balance_usd - v_amt, last_activity_at = NOW()
      WHERE id = p_card_id;
    ELSE
      UPDATE public.cards
      SET card_balance_usd = card_balance_usd - v_amt, updated_at = NOW()
      WHERE id = p_card_id;
    END IF;

    UPDATE public.wallets
    SET available_balance = available_balance + v_amt, updated_at = NOW()
    WHERE id = v_wallet.id;

    INSERT INTO public.transactions (
      id, idempotency_key, user_id, transaction_type, status,
      destination_wallet_id, source_amount, source_currency,
      destination_amount, destination_currency, fee_amount, fee_currency,
      title, description
    ) VALUES (
      v_tx_id, v_idem, v_uid, 'DEPOSIT'::transaction_type_enum, 'COMPLETED'::transaction_status_enum,
      v_wallet.id, v_amt, 'USD', v_amt, 'USD', 0, 'USD',
      'Card Unload •••• ' || v_last4, 'Returned funds from virtual Visa card'
    );

    RETURN jsonb_build_object(
      'ok', TRUE,
      'direction', 'UNLOAD',
      'newWalletBalance', ROUND((v_wallet.available_balance + v_amt)::NUMERIC, 2),
      'newCardBalance', ROUND((v_card_bal - v_amt)::NUMERIC, 2)
    );
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.customer_card_float_transfer(UUID, TEXT, NUMERIC) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.customer_card_float_transfer(UUID, TEXT, NUMERIC) TO authenticated;

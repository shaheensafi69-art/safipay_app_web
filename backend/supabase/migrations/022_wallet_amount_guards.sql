-- Preserve the signatures and grants from 004 and 006.
BEGIN;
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

  IF p_gross_amount_usd IS NULL OR p_gross_amount_usd::text IN ('NaN','Infinity','-Infinity')
     OR p_gross_amount_usd <> trunc(p_gross_amount_usd, 4) THEN
    RAISE EXCEPTION 'Invalid withdrawal precision';
  END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_uid::text || ':' || v_idem, 0));
  -- Idempotency guard
  SELECT * INTO v_existing
  FROM public.crypto_withdrawals
  WHERE idempotency_key = v_idem AND user_id = v_uid;

  IF FOUND THEN
    IF v_existing.asset_code IS DISTINCT FROM v_asset OR v_existing.network IS DISTINCT FROM v_net
       OR v_existing.destination_address IS DISTINCT FROM v_addr
       OR v_existing.gross_amount_usd IS DISTINCT FROM p_gross_amount_usd THEN
      RAISE EXCEPTION 'Withdrawal key already used with different details';
    END IF;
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
  IF v_amt < 0.01 OR v_amt > 100000 OR p_amount_usd <> trunc(p_amount_usd, 2) THEN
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
COMMIT;

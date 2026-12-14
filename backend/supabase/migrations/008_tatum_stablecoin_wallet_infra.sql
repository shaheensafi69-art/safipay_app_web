-- ==============================================================================
-- SAFIPAY ENTERPRISE STABLECOIN WALLET INFRASTRUCTURE (TATUM MPC)
-- Assets: USDT (TRON TRC-20) & Native USDC (Polygon PoS ERC-20) ONLY
-- Migration: 008_tatum_stablecoin_wallet_infra.sql
-- ==============================================================================

-- 1. Network Configuration Registry (Centralized, Environment-Scoped)
CREATE TABLE IF NOT EXISTS public.wallet_network_config (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  environment VARCHAR(16) NOT NULL CHECK (environment IN ('testnet', 'mainnet')),
  network_key VARCHAR(32) NOT NULL, -- TRON | POLYGON
  tatum_chain VARCHAR(32) NOT NULL, -- tron-mainnet | tron-testnet | polygon-mainnet | polygon-amoy-testnet
  smart_wallet_chain VARCHAR(32) NOT NULL, -- TRON_MAINNET | TRON_NILE | POLYGON_MAINNET | POLYGON_AMOY
  caip2_chain_id VARCHAR(48) NOT NULL, -- tron:mainnet | tron:nile | eip155:137 | eip155:80002
  evm_chain_id INT,
  native_gas_symbol VARCHAR(12) NOT NULL, -- TRX | POL
  min_gas_reserve_alert NUMERIC(24,6) NOT NULL DEFAULT 50,
  required_confirmations INT NOT NULL DEFAULT 19,
  explorer_tx_base_url TEXT NOT NULL,
  explorer_addr_base_url TEXT NOT NULL,
  deposits_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  withdrawals_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  provider_verified BOOLEAN NOT NULL DEFAULT TRUE,
  is_visible_in_app BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (environment, network_key)
);

-- 2. Official Token Contract Registry (Strictly USDT TRC-20 & Circle Native USDC Polygon)
CREATE TABLE IF NOT EXISTS public.wallet_token_registry (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  environment VARCHAR(16) NOT NULL CHECK (environment IN ('testnet', 'mainnet')),
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC')),
  network_key VARCHAR(32) NOT NULL,
  standard VARCHAR(24) NOT NULL, -- TRC-20 | ERC-20
  contract_address VARCHAR(128) NOT NULL,
  tatum_notification_alias VARCHAR(64), -- e.g. USDT_TRON documented behavior
  decimals INT NOT NULL DEFAULT 6 CHECK (decimals = 6),
  min_deposit NUMERIC(24,6) NOT NULL DEFAULT 5.000000,
  min_withdrawal NUMERIC(24,6) NOT NULL DEFAULT 10.000000,
  max_withdrawal_single NUMERIC(24,6) NOT NULL DEFAULT 10000.000000,
  daily_withdrawal_limit NUMERIC(24,6) NOT NULL DEFAULT 25000.000000,
  monthly_withdrawal_limit NUMERIC(24,6) NOT NULL DEFAULT 150000.000000,
  fixed_withdrawal_fee NUMERIC(24,6) NOT NULL DEFAULT 1.500000,
  deposit_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  withdrawal_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  is_native_issuer BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (environment, asset_symbol, network_key),
  UNIQUE (environment, network_key, contract_address)
);

-- Seed Mainnet & Testnet configurations
INSERT INTO public.wallet_network_config (
  environment, network_key, tatum_chain, smart_wallet_chain, caip2_chain_id,
  evm_chain_id, native_gas_symbol, min_gas_reserve_alert, required_confirmations,
  explorer_tx_base_url, explorer_addr_base_url, deposits_enabled, withdrawals_enabled, is_visible_in_app
) VALUES
  ('mainnet', 'TRON', 'tron-mainnet', 'TRON_MAINNET', 'tron:mainnet', NULL, 'TRX', 250.000000, 19, 'https://tronscan.org/#/transaction/', 'https://tronscan.org/#/address/', TRUE, FALSE, TRUE),
  ('mainnet', 'POLYGON', 'polygon-mainnet', 'POLYGON_MAINNET', 'eip155:137', 137, 'POL', 25.000000, 64, 'https://polygonscan.com/tx/', 'https://polygonscan.com/address/', TRUE, FALSE, TRUE),
  ('testnet', 'TRON', 'tron-testnet', 'TRON_NILE', 'tron:nile', NULL, 'TRX', 50.000000, 10, 'https://nile.tronscan.org/#/transaction/', 'https://nile.tronscan.org/#/address/', TRUE, TRUE, TRUE),
  ('testnet', 'POLYGON', 'polygon-amoy-testnet', 'POLYGON_AMOY', 'eip155:80002', 80002, 'POL', 5.000000, 12, 'https://amoy.polygonscan.com/tx/', 'https://amoy.polygonscan.com/address/', TRUE, TRUE, TRUE)
ON CONFLICT (environment, network_key) DO NOTHING;

INSERT INTO public.wallet_token_registry (
  environment, asset_symbol, network_key, standard, contract_address, tatum_notification_alias,
  decimals, min_deposit, min_withdrawal, fixed_withdrawal_fee
) VALUES
  ('mainnet', 'USDT', 'TRON', 'TRC-20', 'TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t', 'USDT_TRON', 6, 5.000000, 10.000000, 1.500000),
  ('mainnet', 'USDC', 'POLYGON', 'ERC-20', '0x3c499c542cef5e3811e1192ce70d8cc03d5c3359', NULL, 6, 5.000000, 10.000000, 0.800000),
  -- Testnet tokens (TRON Nile & Polygon Amoy official test contracts; verified independently before mainnet)
  ('testnet', 'USDT', 'TRON', 'TRC-20', 'TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf', 'USDT_TRON', 6, 1.000000, 2.000000, 0.500000),
  ('testnet', 'USDC', 'POLYGON', 'ERC-20', '0x41E94Eb019C0762f9Bfcf9Fb1E58725BfB0e7582', NULL, 6, 1.000000, 2.000000, 0.500000)
ON CONFLICT (environment, asset_symbol, network_key) DO NOTHING;

-- 3. Extend user_wallets cleanly + Tatum MPC Wallet Identity table
ALTER TABLE IF EXISTS public.user_wallets
  ADD COLUMN IF NOT EXISTS usdt_available NUMERIC(24,6) NOT NULL DEFAULT 0.000000,
  ADD COLUMN IF NOT EXISTS usdc_available NUMERIC(24,6) NOT NULL DEFAULT 0.000000;

CREATE TABLE IF NOT EXISTS public.user_mpc_wallets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet' CHECK (environment IN ('testnet', 'mainnet')),
  tatum_client_id VARCHAR(128) NOT NULL,
  tatum_wallet_id VARCHAR(128) NOT NULL,
  curve VARCHAR(24) NOT NULL DEFAULT 'SECP256K1',
  secp256k1_public_key TEXT,
  -- AES-256-GCM encrypted server share envelope; NEVER plaintext and NEVER exposed to client
  encrypted_secp256k1_share TEXT,
  encrypted_client_token TEXT,
  provisioning_status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE' CHECK (provisioning_status IN ('PENDING', 'ACTIVE', 'FROZEN', 'RECOVERY_REQUIRED')),
  idempotency_key VARCHAR(128) UNIQUE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, environment)
);

-- 4. Permanent Wallet Addresses (wallet_addresses & wallet_deposit_addresses)
CREATE TABLE IF NOT EXISTS public.wallet_addresses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  mpc_wallet_id UUID REFERENCES public.user_mpc_wallets(id) ON DELETE CASCADE,
  environment VARCHAR(16) NOT NULL CHECK (environment IN ('testnet', 'mainnet')),
  network_key VARCHAR(32) NOT NULL, -- TRON | POLYGON
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC')),
  address VARCHAR(128) NOT NULL,
  address_role VARCHAR(24) NOT NULL DEFAULT 'DEPOSIT' CHECK (address_role IN ('DEPOSIT', 'TREASURY', 'GAS_SPONSOR')),
  token_contract VARCHAR(128) NOT NULL,
  tatum_subscription_id VARCHAR(128),
  status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('PENDING', 'ACTIVE', 'FROZEN', 'RETIRED')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, environment, network_key, address_role),
  UNIQUE (environment, network_key, address)
);

CREATE TABLE IF NOT EXISTS public.wallet_deposit_addresses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  wallet_address_id UUID NOT NULL REFERENCES public.wallet_addresses(id) ON DELETE CASCADE,
  environment VARCHAR(16) NOT NULL CHECK (environment IN ('testnet', 'mainnet')),
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC')),
  network_key VARCHAR(32) NOT NULL,
  contract_address VARCHAR(128) NOT NULL,
  address VARCHAR(128) NOT NULL,
  tatum_subscription_id VARCHAR(128),
  is_permanent BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, environment, asset_symbol, network_key),
  UNIQUE (environment, network_key, asset_symbol, address)
);

-- 5. Per-Asset Stablecoin Ledger Balances (Available / Pending / Reserved — 6dp exact)
CREATE TABLE IF NOT EXISTS public.wallet_assets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet' CHECK (environment IN ('testnet', 'mainnet')),
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC')),
  network_key VARCHAR(32) NOT NULL,
  available_balance NUMERIC(24,6) NOT NULL DEFAULT 0.000000 CHECK (available_balance >= 0),
  pending_balance NUMERIC(24,6) NOT NULL DEFAULT 0.000000 CHECK (pending_balance >= 0),
  reserved_balance NUMERIC(24,6) NOT NULL DEFAULT 0.000000 CHECK (reserved_balance >= 0),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, environment, asset_symbol)
);

-- 6. Stablecoin Double-Entry Accounting Ledger
CREATE TABLE IF NOT EXISTS public.wallet_ledger_accounts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  account_code VARCHAR(64) UNIQUE NOT NULL,
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC', 'USD', 'TRX', 'POL')),
  account_type VARCHAR(24) NOT NULL CHECK (account_type IN ('ASSET', 'LIABILITY', 'REVENUE', 'EXPENSE', 'RESERVE', 'TREASURY')),
  description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO public.wallet_ledger_accounts (account_code, asset_symbol, account_type, description) VALUES
  ('CUSTOMER_USDT_AVAILABLE', 'USDT', 'LIABILITY', 'Customer spendable USDT on TRON TRC-20'),
  ('CUSTOMER_USDT_PENDING', 'USDT', 'LIABILITY', 'Unconfirmed USDT pending network finality'),
  ('CUSTOMER_USDT_RESERVED', 'USDT', 'LIABILITY', 'Reserved USDT awaiting withdrawal/card funding'),
  ('CUSTOMER_USDC_AVAILABLE', 'USDC', 'LIABILITY', 'Customer spendable Native USDC on Polygon'),
  ('CUSTOMER_USDC_PENDING', 'USDC', 'LIABILITY', 'Unconfirmed USDC pending network finality'),
  ('CUSTOMER_USDC_RESERVED', 'USDC', 'LIABILITY', 'Reserved USDC awaiting withdrawal/card funding'),
  ('TREASURY_USDT_OMNIBUS', 'USDT', 'TREASURY', 'SafiPay swept TRC-20 USDT omnibus treasury'),
  ('TREASURY_USDC_OMNIBUS', 'USDC', 'TREASURY', 'SafiPay swept Polygon Native USDC treasury'),
  ('REVENUE_WITHDRAWAL_FEES_USDT', 'USDT', 'REVENUE', 'Withdrawal fee revenue USDT'),
  ('REVENUE_WITHDRAWAL_FEES_USDC', 'USDC', 'REVENUE', 'Withdrawal fee revenue USDC'),
  ('GAS_RESERVE_TRX', 'TRX', 'RESERVE', 'Operational TRON TRX / Energy reserve'),
  ('GAS_RESERVE_POL', 'POL', 'RESERVE', 'Operational Polygon POL gas reserve')
ON CONFLICT (account_code) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.wallet_ledger_entries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  operation_id UUID NOT NULL DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC', 'USD', 'TRX', 'POL')),
  amount NUMERIC(24,6) NOT NULL CHECK (amount > 0),
  debit_account VARCHAR(64) NOT NULL,
  credit_account VARCHAR(64) NOT NULL,
  operation_type VARCHAR(40) NOT NULL CHECK (operation_type IN (
    'DEPOSIT_DETECTED', 'DEPOSIT_CONFIRMED', 'DEPOSIT_REORG_REVERSAL',
    'WITHDRAWAL_RESERVE', 'WITHDRAWAL_RELEASE', 'WITHDRAWAL_SETTLED', 'WITHDRAWAL_FEE',
    'INTERNAL_TRANSFER', 'SWEEP_TO_TREASURY', 'GAS_FUNDING',
    'KTAP_FUND_RESERVE', 'KTAP_FUND_SETTLED', 'KTAP_FUND_REVERSAL', 'ADMIN_ADJUSTMENT'
  )),
  related_tx_id UUID,
  blockchain_tx_hash VARCHAR(128),
  idempotency_key VARCHAR(160) UNIQUE NOT NULL,
  status VARCHAR(24) NOT NULL DEFAULT 'POSTED' CHECK (status IN ('POSTED', 'REVERSED')),
  audit_metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. Blockchain Deposits & State Machine
CREATE TABLE IF NOT EXISTS public.wallet_deposits (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC')),
  network_key VARCHAR(32) NOT NULL,
  token_contract VARCHAR(128) NOT NULL,
  destination_address VARCHAR(128) NOT NULL,
  sender_address VARCHAR(128),
  tx_hash VARCHAR(128) NOT NULL,
  log_index INT NOT NULL DEFAULT 0,
  block_number BIGINT,
  amount NUMERIC(24,6) NOT NULL CHECK (amount > 0),
  confirmations INT NOT NULL DEFAULT 0,
  required_confirmations INT NOT NULL DEFAULT 19,
  status VARCHAR(32) NOT NULL DEFAULT 'DETECTED' CHECK (status IN (
    'DETECTED', 'PENDING_CONFIRMATIONS', 'CONFIRMED', 'CREDITED', 'UNDER_REVIEW', 'FAILED', 'REORGED'
  )),
  review_reason TEXT,
  sweep_status VARCHAR(24) NOT NULL DEFAULT 'UNSWEPT' CHECK (sweep_status IN ('UNSWEPT', 'QUEUED', 'SWEPT', 'FAILED')),
  detected_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  credited_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (environment, network_key, tx_hash, token_contract, log_index)
);

-- 8. External Blockchain Withdrawals & Status Lifecycle
CREATE TABLE IF NOT EXISTS public.wallet_withdrawals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC')),
  network_key VARCHAR(32) NOT NULL,
  token_contract VARCHAR(128) NOT NULL,
  source_address VARCHAR(128),
  destination_address VARCHAR(128) NOT NULL,
  requested_amount NUMERIC(24,6) NOT NULL CHECK (requested_amount > 0),
  customer_fee NUMERIC(24,6) NOT NULL DEFAULT 0 CHECK (customer_fee >= 0),
  estimated_gas_cost NUMERIC(24,6) NOT NULL DEFAULT 0,
  total_debit NUMERIC(24,6) NOT NULL CHECK (total_debit > 0),
  net_sent NUMERIC(24,6) NOT NULL CHECK (net_sent > 0),
  idempotency_key VARCHAR(160) UNIQUE NOT NULL,
  tx_hash VARCHAR(128),
  confirmations INT NOT NULL DEFAULT 0,
  risk_score INT NOT NULL DEFAULT 0,
  requires_manual_review BOOLEAN NOT NULL DEFAULT FALSE,
  reviewed_by UUID,
  review_notes TEXT,
  status VARCHAR(32) NOT NULL DEFAULT 'REQUESTED' CHECK (status IN (
    'REQUESTED', 'UNDER_REVIEW', 'APPROVED', 'RESERVED', 'SIGNING', 'BROADCAST',
    'PENDING_CONFIRMATION', 'COMPLETED', 'FAILED', 'REJECTED', 'CANCELLED', 'REFUNDED'
  )),
  last_error TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  broadcast_at TIMESTAMPTZ,
  completed_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 9. Internal Stablecoin Transfers & Unified Customer Transactions
CREATE TABLE IF NOT EXISTS public.wallet_internal_transfers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  recipient_user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC')),
  amount NUMERIC(24,6) NOT NULL CHECK (amount > 0),
  idempotency_key VARCHAR(160) UNIQUE NOT NULL,
  compliance_status VARCHAR(24) NOT NULL DEFAULT 'CLEARED' CHECK (compliance_status IN ('CLEARED', 'HELD', 'BLOCKED')),
  status VARCHAR(24) NOT NULL DEFAULT 'COMPLETED',
  note TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.wallet_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  tx_category VARCHAR(32) NOT NULL CHECK (tx_category IN (
    'DEPOSIT', 'WITHDRAWAL', 'INTERNAL_SEND', 'INTERNAL_RECEIVE', 'CARD_FUNDING', 'ADJUSTMENT'
  )),
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC', 'USD')),
  network_key VARCHAR(32),
  amount NUMERIC(24,6) NOT NULL,
  fee_amount NUMERIC(24,6) NOT NULL DEFAULT 0,
  tx_hash VARCHAR(128),
  sender_address VARCHAR(128),
  recipient_address VARCHAR(128),
  confirmations INT NOT NULL DEFAULT 0,
  status VARCHAR(32) NOT NULL,
  explorer_url TEXT,
  related_record_id UUID,
  idempotency_key VARCHAR(160) UNIQUE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. Durable Tatum Webhook Inbox & Retry Attempts
CREATE TABLE IF NOT EXISTS public.wallet_webhook_inbox (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  provider VARCHAR(24) NOT NULL DEFAULT 'TATUM',
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  route_network VARCHAR(32) NOT NULL, -- TRON | POLYGON
  provider_event_id VARCHAR(160),
  dedup_identity VARCHAR(255) UNIQUE NOT NULL, -- env:chain:txHash:contract:logIndex
  tx_hash VARCHAR(128),
  block_number BIGINT,
  chain VARCHAR(48),
  token_contract VARCHAR(128),
  receiving_address VARCHAR(128),
  sender_address VARCHAR(128),
  amount_raw TEXT,
  event_type VARCHAR(64),
  raw_payload JSONB NOT NULL,
  signature_header TEXT,
  signature_verified BOOLEAN NOT NULL DEFAULT FALSE,
  processing_status VARCHAR(24) NOT NULL DEFAULT 'PENDING' CHECK (processing_status IN ('PENDING', 'PROCESSED', 'FAILED', 'DEAD_LETTER', 'IGNORED')),
  retry_count INT NOT NULL DEFAULT 0,
  next_retry_at TIMESTAMPTZ,
  last_error TEXT,
  first_received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  last_processed_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS public.wallet_webhook_attempts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  inbox_id UUID NOT NULL REFERENCES public.wallet_webhook_inbox(id) ON DELETE CASCADE,
  attempt_no INT NOT NULL,
  outcome VARCHAR(24) NOT NULL CHECK (outcome IN ('SUCCEEDED', 'FAILED')),
  error_message TEXT,
  attempted_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 11. Provider Operations, Fees, Gas Reserves, Treasury Sweeps & Reconciliation
CREATE TABLE IF NOT EXISTS public.wallet_provider_operations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  operation_type VARCHAR(48) NOT NULL,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  idempotency_key VARCHAR(160) UNIQUE NOT NULL,
  provider_ref VARCHAR(160),
  status VARCHAR(24) NOT NULL DEFAULT 'STARTED' CHECK (status IN ('STARTED', 'SUCCEEDED', 'AMBIGUOUS', 'FAILED', 'RECOVERED')),
  request_meta JSONB NOT NULL DEFAULT '{}'::jsonb,
  response_meta JSONB NOT NULL DEFAULT '{}'::jsonb,
  error_message TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.wallet_fee_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  operation_type VARCHAR(32) NOT NULL,
  asset_symbol VARCHAR(12) NOT NULL,
  network_key VARCHAR(32) NOT NULL,
  customer_fee NUMERIC(24,6) NOT NULL DEFAULT 0,
  network_gas_fee NUMERIC(24,6) NOT NULL DEFAULT 0,
  gas_asset VARCHAR(12),
  related_tx_id UUID,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.wallet_gas_operations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  network_key VARCHAR(32) NOT NULL,
  gas_asset VARCHAR(12) NOT NULL, -- TRX | POL
  operation_type VARCHAR(32) NOT NULL CHECK (operation_type IN ('RESERVE_CHECK', 'GAS_TOPUP', 'TX_SPEND', 'LOW_GAS_ALERT')),
  wallet_address VARCHAR(128),
  amount NUMERIC(24,6) NOT NULL DEFAULT 0,
  reserve_balance_after NUMERIC(24,6),
  energy_used BIGINT,
  bandwidth_used BIGINT,
  tx_hash VARCHAR(128),
  status VARCHAR(24) NOT NULL DEFAULT 'COMPLETED',
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.wallet_sweep_operations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  deposit_id UUID REFERENCES public.wallet_deposits(id) ON DELETE SET NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC')),
  network_key VARCHAR(32) NOT NULL,
  token_contract VARCHAR(128) NOT NULL,
  from_address VARCHAR(128) NOT NULL,
  treasury_address VARCHAR(128) NOT NULL,
  amount NUMERIC(24,6) NOT NULL CHECK (amount > 0),
  gas_cost_native NUMERIC(24,6) NOT NULL DEFAULT 0,
  tx_hash VARCHAR(128),
  idempotency_key VARCHAR(160) UNIQUE NOT NULL,
  status VARCHAR(24) NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'BROADCAST', 'COMPLETED', 'FAILED')),
  error_message TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS public.wallet_reconciliation_runs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  status VARCHAR(24) NOT NULL DEFAULT 'COMPLETED',
  deposits_checked INT NOT NULL DEFAULT 0,
  withdrawals_checked INT NOT NULL DEFAULT 0,
  sweeps_checked INT NOT NULL DEFAULT 0,
  discrepancies_found INT NOT NULL DEFAULT 0,
  trx_reserve_balance NUMERIC(24,6),
  pol_reserve_balance NUMERIC(24,6),
  summary JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.wallet_risk_reviews (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  entity_type VARCHAR(32) NOT NULL CHECK (entity_type IN ('DEPOSIT', 'WITHDRAWAL', 'ADDRESS', 'CARD_FUNDING')),
  entity_id UUID,
  risk_level VARCHAR(16) NOT NULL CHECK (risk_level IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
  reason TEXT NOT NULL,
  resolution VARCHAR(24) NOT NULL DEFAULT 'OPEN' CHECK (resolution IN ('OPEN', 'APPROVED', 'REJECTED', 'ESCALATED')),
  reviewed_by UUID,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  resolved_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS public.wallet_audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id UUID,
  actor_role VARCHAR(32) NOT NULL DEFAULT 'SYSTEM',
  action VARCHAR(64) NOT NULL,
  target_table VARCHAR(64),
  target_id UUID,
  details JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 12. Stablecoin-to-KTAP Card Funding Bridge (Strictly Separate Financial Link)
CREATE TABLE IF NOT EXISTS public.wallet_card_funding_links (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  card_id UUID NOT NULL,
  ktap_card_id VARCHAR(128) NOT NULL,
  environment VARCHAR(16) NOT NULL DEFAULT 'testnet',
  source_asset VARCHAR(12) NOT NULL CHECK (source_asset IN ('USDT', 'USDC')),
  source_amount NUMERIC(24,6) NOT NULL CHECK (source_amount > 0),
  conversion_rate NUMERIC(18,8) NOT NULL,
  gross_usd_amount NUMERIC(18,4) NOT NULL,
  safipay_fee_usd NUMERIC(18,4) NOT NULL DEFAULT 0,
  provider_fee_usd NUMERIC(18,4) NOT NULL DEFAULT 0,
  net_card_topup_usd NUMERIC(18,2) NOT NULL CHECK (net_card_topup_usd > 0),
  wallet_idempotency_key VARCHAR(160) UNIQUE NOT NULL,
  ktap_idempotency_key VARCHAR(128) UNIQUE NOT NULL,
  status VARCHAR(24) NOT NULL DEFAULT 'QUOTED' CHECK (status IN (
    'QUOTED', 'RESERVED', 'KTAP_SUBMITTED', 'KTAP_AMBIGUOUS', 'COMPLETED', 'REVERSED', 'FAILED'
  )),
  last_error TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at TIMESTAMPTZ
);

-- Optional whitelisted withdrawal addresses with cooling-off support
CREATE TABLE IF NOT EXISTS public.wallet_address_whitelist (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  asset_symbol VARCHAR(12) NOT NULL CHECK (asset_symbol IN ('USDT', 'USDC')),
  network_key VARCHAR(32) NOT NULL,
  address VARCHAR(128) NOT NULL,
  label TEXT,
  cooling_off_until TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '24 hours'),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (user_id, network_key, address)
);

-- Indexes & RLS
CREATE INDEX IF NOT EXISTS idx_mpc_wallets_user ON public.user_mpc_wallets(user_id);
CREATE INDEX IF NOT EXISTS idx_wallet_deposits_user ON public.wallet_deposits(user_id, detected_at DESC);
CREATE INDEX IF NOT EXISTS idx_wallet_withdrawals_user ON public.wallet_withdrawals(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_wallet_txs_user ON public.wallet_transactions(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_wallet_webhook_status ON public.wallet_webhook_inbox(processing_status, first_received_at DESC);
CREATE INDEX IF NOT EXISTS idx_wallet_card_links_user ON public.wallet_card_funding_links(user_id, created_at DESC);

ALTER TABLE public.user_mpc_wallets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_deposit_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_assets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_ledger_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_deposits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_withdrawals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_card_funding_links ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.wallet_address_whitelist ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users read own deposit addresses" ON public.wallet_deposit_addresses;
CREATE POLICY "Users read own deposit addresses" ON public.wallet_deposit_addresses FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users read own wallet assets" ON public.wallet_assets;
CREATE POLICY "Users read own wallet assets" ON public.wallet_assets FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users read own deposits" ON public.wallet_deposits;
CREATE POLICY "Users read own deposits" ON public.wallet_deposits FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users read own withdrawals" ON public.wallet_withdrawals;
CREATE POLICY "Users read own withdrawals" ON public.wallet_withdrawals FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users read own wallet txs" ON public.wallet_transactions;
CREATE POLICY "Users read own wallet txs" ON public.wallet_transactions FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users read own card funding links" ON public.wallet_card_funding_links;
CREATE POLICY "Users read own card funding links" ON public.wallet_card_funding_links FOR SELECT USING (auth.uid() = user_id);

-- Strict server-only mutation: never allow client direct writes to financial ledger or MPC tables
REVOKE INSERT, UPDATE, DELETE ON public.user_mpc_wallets, public.wallet_addresses, public.wallet_deposit_addresses,
  public.wallet_assets, public.wallet_ledger_entries, public.wallet_deposits, public.wallet_withdrawals,
  public.wallet_transactions, public.wallet_card_funding_links FROM anon, authenticated;

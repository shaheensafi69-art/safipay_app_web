-- ==============================================================================
-- SAFIPAY CORE LEDGER & BANKING SECURITY SCHEMA
-- Migration: 001_safipay_core_ledger.sql
-- Target: Supabase PostgreSQL (ACID Compliant Double-Entry Ledger & RLS)
-- ==============================================================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ------------------------------------------------------------------------------
-- 1. USERS PROFILE
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.users_profile (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    safipay_tag VARCHAR(32) UNIQUE,
    full_name TEXT,
    email TEXT UNIQUE,
    phone TEXT,
    date_of_birth DATE,
    country_code VARCHAR(8) DEFAULT 'AF',
    residential_address TEXT,
    kyc_status VARCHAR(20) NOT NULL DEFAULT 'UNVERIFIED' CHECK (kyc_status IN ('UNVERIFIED', 'PENDING', 'APPROVED', 'REJECTED')),
    kyc_rejection_reason TEXT,
    is_account_frozen BOOLEAN NOT NULL DEFAULT FALSE,
    declined_tx_count_30d INT NOT NULL DEFAULT 0,
    total_tx_count_30d INT NOT NULL DEFAULT 0,
    preferred_lang VARCHAR(5) NOT NULL DEFAULT 'en' CHECK (preferred_lang IN ('en', 'fa')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Index for fast lookup by tag, email, or phone
CREATE INDEX IF NOT EXISTS idx_users_profile_safipay_tag ON public.users_profile(safipay_tag);
CREATE INDEX IF NOT EXISTS idx_users_profile_email ON public.users_profile(email);
CREATE INDEX IF NOT EXISTS idx_users_profile_kyc_status ON public.users_profile(kyc_status);

-- ------------------------------------------------------------------------------
-- 2. KYC SUBMISSIONS (Private R2 Vault References)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.kyc_submissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    document_type VARCHAR(32) NOT NULL CHECK (document_type IN ('AFGHAN_PASSPORT', 'RESIDENCY_PERMIT', 'NATIONAL_ID')),
    document_number VARCHAR(64) NOT NULL,
    front_r2_key TEXT NOT NULL,
    back_r2_key TEXT,
    selfie_r2_key TEXT NOT NULL,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reviewed_at TIMESTAMPTZ,
    admin_notes TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'APPROVED', 'REJECTED'))
);

CREATE INDEX IF NOT EXISTS idx_kyc_submissions_user_id ON public.kyc_submissions(user_id);
CREATE INDEX IF NOT EXISTS idx_kyc_submissions_status ON public.kyc_submissions(status);

-- ------------------------------------------------------------------------------
-- 3. USER WALLETS & SYSTEM LEDGER
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.user_wallets (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID UNIQUE NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    available_balance NUMERIC(18,4) NOT NULL DEFAULT 0.0000 CHECK (available_balance >= 0),
    currency VARCHAR(5) NOT NULL DEFAULT 'USD',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_user_wallets_user_id ON public.user_wallets(user_id);

-- System chart of accounts
CREATE TABLE IF NOT EXISTS public.system_ledger_accounts (
    account_code VARCHAR(40) PRIMARY KEY,
    description TEXT NOT NULL,
    balance NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
    currency VARCHAR(5) NOT NULL DEFAULT 'USD',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed System Ledger Accounts
INSERT INTO public.system_ledger_accounts (account_code, description) VALUES
    ('MASTER_KTAP_FLOAT', 'Master Ktap Float Pool for Virtual Card Issuance and Loads'),
    ('REVENUE_CARD_ISSUANCE', 'SafiPay Net Revenue from $8.00 Card Issuance Fee'),
    ('REVENUE_TOPUP_FEES', 'SafiPay Net Revenue from 3.25% Top-up & 3.5% Visa Direct Deposits'),
    ('REVENUE_FX_MARKUP', 'SafiPay Net Revenue from 0.75% FX Conversion Markup'),
    ('REVENUE_DECLINE_PENALTY', 'SafiPay Net Revenue from $0.30 Excessive Decline Penalties')
ON CONFLICT (account_code) DO NOTHING;

-- Immutable Double-Entry Ledger Entries
CREATE TABLE IF NOT EXISTS public.ledger_entries (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tx_group_id UUID NOT NULL,
    account_owner_id UUID REFERENCES public.users_profile(id) ON DELETE SET NULL,
    account_code VARCHAR(40) NOT NULL,
    entry_type VARCHAR(10) NOT NULL CHECK (entry_type IN ('DEBIT', 'CREDIT')),
    amount NUMERIC(18,4) NOT NULL CHECK (amount > 0),
    balance_after NUMERIC(18,4),
    category VARCHAR(40) NOT NULL CHECK (category IN (
        'CRYPTO_DEPOSIT', 'CARD_ISSUANCE', 'CARD_LOAD', 'CARD_UNLOAD',
        'CARD_PURCHASE', 'VISA_DIRECT_IN', 'P2P_SEND', 'P2P_RECEIVE', 'DECLINE_PENALTY'
    )),
    idempotency_key VARCHAR(128) UNIQUE,
    metadata JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ledger_entries_group_id ON public.ledger_entries(tx_group_id);
CREATE INDEX IF NOT EXISTS idx_ledger_entries_owner ON public.ledger_entries(account_owner_id);
CREATE INDEX IF NOT EXISTS idx_ledger_entries_code ON public.ledger_entries(account_code);
CREATE INDEX IF NOT EXISTS idx_ledger_entries_idempotency ON public.ledger_entries(idempotency_key);

-- ------------------------------------------------------------------------------
-- 4. VIRTUAL CARDS (Ktap B2B Card Engine)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.virtual_cards (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    ktap_card_id VARCHAR(64) UNIQUE NOT NULL,
    card_last4 CHAR(4) NOT NULL,
    expiry_month CHAR(2) NOT NULL,
    expiry_year CHAR(4) NOT NULL,
    card_label VARCHAR(64) DEFAULT 'SafiPay Platinum Visa',
    dedicated_crypto_deposit_address VARCHAR(128),
    status VARCHAR(15) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'FROZEN', 'CLOSED')),
    accepted_60day_policy BOOLEAN NOT NULL DEFAULT FALSE,
    cumulative_60d_volume NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
    last_activity_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    alert_45d_sent BOOLEAN NOT NULL DEFAULT FALSE,
    alert_55d_sent BOOLEAN NOT NULL DEFAULT FALSE,
    issued_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    closed_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_virtual_cards_user_id ON public.virtual_cards(user_id);
CREATE INDEX IF NOT EXISTS idx_virtual_cards_ktap_id ON public.virtual_cards(ktap_card_id);
CREATE INDEX IF NOT EXISTS idx_virtual_cards_status ON public.virtual_cards(status);

-- ------------------------------------------------------------------------------
-- 5. CARD TRANSACTIONS
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.card_transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    card_id UUID NOT NULL REFERENCES public.virtual_cards(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    ktap_tx_id VARCHAR(128) UNIQUE NOT NULL,
    tx_type VARCHAR(32) NOT NULL CHECK (tx_type IN ('AUTHORIZATION', 'SETTLEMENT', 'REFUND', 'VISA_DIRECT_DEPOSIT', 'DECLINED')),
    merchant_name TEXT,
    mcc VARCHAR(10),
    billing_amount_usd NUMERIC(18,4) NOT NULL,
    original_amount NUMERIC(18,4),
    original_currency VARCHAR(5),
    safipay_fee_usd NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
    status VARCHAR(20) NOT NULL DEFAULT 'COMPLETED' CHECK (status IN ('PENDING', 'COMPLETED', 'DECLINED', 'REVERSED')),
    decline_reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_card_transactions_card_id ON public.card_transactions(card_id);
CREATE INDEX IF NOT EXISTS idx_card_transactions_user_id ON public.card_transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_card_transactions_ktap_tx_id ON public.card_transactions(ktap_tx_id);

-- ------------------------------------------------------------------------------
-- 6. PLATFORM SETTINGS (Single-Row Live Business Rules Table)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.platform_settings (
    id INT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    card_issuance_fee_usd NUMERIC(10,2) NOT NULL DEFAULT 8.00,
    min_initial_card_load_usd NUMERIC(10,2) NOT NULL DEFAULT 10.00,
    crypto_topup_fee_percent NUMERIC(5,2) NOT NULL DEFAULT 3.25,
    visa_direct_deposit_fee_percent NUMERIC(5,2) NOT NULL DEFAULT 3.50,
    fx_markup_percent NUMERIC(5,2) NOT NULL DEFAULT 0.75,
    inactivity_max_days INT NOT NULL DEFAULT 60,
    inactivity_min_volume_usd NUMERIC(10,2) NOT NULL DEFAULT 200.00,
    free_declines_per_month INT NOT NULL DEFAULT 3,
    decline_penalty_usd NUMERIC(10,2) NOT NULL DEFAULT 0.30,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Pre-seed single-row business settings
INSERT INTO public.platform_settings (
    id, card_issuance_fee_usd, min_initial_card_load_usd,
    crypto_topup_fee_percent, visa_direct_deposit_fee_percent, fx_markup_percent,
    inactivity_max_days, inactivity_min_volume_usd, free_declines_per_month, decline_penalty_usd
) VALUES (
    1, 8.00, 10.00, 3.25, 3.50, 0.75, 60, 200.00, 3, 0.30
) ON CONFLICT (id) DO UPDATE SET
    card_issuance_fee_usd = EXCLUDED.card_issuance_fee_usd,
    min_initial_card_load_usd = EXCLUDED.min_initial_card_load_usd,
    crypto_topup_fee_percent = EXCLUDED.crypto_topup_fee_percent,
    visa_direct_deposit_fee_percent = EXCLUDED.visa_direct_deposit_fee_percent,
    fx_markup_percent = EXCLUDED.fx_markup_percent,
    inactivity_max_days = EXCLUDED.inactivity_max_days,
    inactivity_min_volume_usd = EXCLUDED.inactivity_min_volume_usd,
    free_declines_per_month = EXCLUDED.free_declines_per_month,
    decline_penalty_usd = EXCLUDED.decline_penalty_usd,
    updated_at = NOW();

-- ------------------------------------------------------------------------------
-- 7. AUTO-PROVISION PROFILE & WALLET ON AUTH.USERS INSERT
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    clean_tag VARCHAR(32);
BEGIN
    clean_tag := 'safi_' || SUBSTRING(REPLACE(NEW.id::text, '-', ''), 1, 8);
    
    INSERT INTO public.users_profile (
        id, email, full_name, safipay_tag, kyc_status, preferred_lang
    ) VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'full_name', split_part(NEW.email, '@', 1)),
        COALESCE(NEW.raw_user_meta_data->>'safipay_tag', clean_tag),
        'UNVERIFIED',
        COALESCE(NEW.raw_user_meta_data->>'preferred_lang', 'en')
    ) ON CONFLICT (id) DO NOTHING;

    INSERT INTO public.user_wallets (
        user_id, available_balance, currency
    ) VALUES (
        NEW.id, 0.0000, 'USD'
    ) ON CONFLICT (user_id) DO NOTHING;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ------------------------------------------------------------------------------
-- 8. ROW LEVEL SECURITY (RLS) POLICIES
-- ------------------------------------------------------------------------------
ALTER TABLE public.users_profile ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.kyc_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_wallets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ledger_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.virtual_cards ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.card_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;

-- users_profile
DROP POLICY IF EXISTS "Users can view own profile" ON public.users_profile;
CREATE POLICY "Users can view own profile" ON public.users_profile
    FOR SELECT USING (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update own profile" ON public.users_profile;
CREATE POLICY "Users can update own profile" ON public.users_profile
    FOR UPDATE USING (auth.uid() = id);

-- kyc_submissions
DROP POLICY IF EXISTS "Users can view own KYC submissions" ON public.kyc_submissions;
CREATE POLICY "Users can view own KYC submissions" ON public.kyc_submissions
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can create own KYC submissions" ON public.kyc_submissions;
CREATE POLICY "Users can create own KYC submissions" ON public.kyc_submissions
    FOR INSERT WITH CHECK (auth.uid() = user_id);

-- user_wallets
DROP POLICY IF EXISTS "Users can view own wallet" ON public.user_wallets;
CREATE POLICY "Users can view own wallet" ON public.user_wallets
    FOR SELECT USING (auth.uid() = user_id);

-- ledger_entries
DROP POLICY IF EXISTS "Users can view own ledger entries" ON public.ledger_entries;
CREATE POLICY "Users can view own ledger entries" ON public.ledger_entries
    FOR SELECT USING (auth.uid() = account_owner_id);

-- virtual_cards
DROP POLICY IF EXISTS "Users can view own cards" ON public.virtual_cards;
CREATE POLICY "Users can view own cards" ON public.virtual_cards
    FOR SELECT USING (auth.uid() = user_id);

-- card_transactions
DROP POLICY IF EXISTS "Users can view own card transactions" ON public.card_transactions;
CREATE POLICY "Users can view own card transactions" ON public.card_transactions
    FOR SELECT USING (auth.uid() = user_id);

-- platform_settings
DROP POLICY IF EXISTS "Anyone authenticated can view platform settings" ON public.platform_settings;
CREATE POLICY "Anyone authenticated can view platform settings" ON public.platform_settings
    FOR SELECT TO authenticated USING (true);

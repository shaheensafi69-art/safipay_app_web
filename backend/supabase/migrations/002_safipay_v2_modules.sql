-- ==============================================================================
-- SAFIPAY EXTENDED BANKING MODULES (V2 SCHEMA)
-- Migration: 002_safipay_v2_modules.sql
-- Adds multi-asset wallet tracking (USD/USDT/USDC), deposits, P2P transfers,
-- Visa Direct, notifications, support tickets, webhook & audit logs.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. WALLET ASSET BALANCES (USD, USDT, USDC)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.wallet_balances (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    asset_code VARCHAR(10) NOT NULL CHECK (asset_code IN ('USD', 'USDT', 'USDC')),
    available_balance NUMERIC(18,4) NOT NULL DEFAULT 0.0000 CHECK (available_balance >= 0),
    pending_balance NUMERIC(18,4) NOT NULL DEFAULT 0.0000 CHECK (pending_balance >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, asset_code)
);

CREATE INDEX IF NOT EXISTS idx_wallet_balances_user ON public.wallet_balances(user_id);

-- Extend handle_new_user to seed USD, USDT, USDC asset balances
CREATE OR REPLACE FUNCTION public.handle_new_user_assets()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.wallet_balances (user_id, asset_code, available_balance)
    VALUES
        (NEW.id, 'USD', 0.0000),
        (NEW.id, 'USDT', 0.0000),
        (NEW.id, 'USDC', 0.0000)
    ON CONFLICT (user_id, asset_code) DO NOTHING;

    INSERT INTO public.notifications (user_id, category, title, description, route)
    VALUES (
        NEW.id,
        'ACCOUNT',
        'Welcome to SafiPay',
        'Complete identity verification to unlock your virtual Visa card and global transfers.',
        '/kyc/introduction'
    );

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ------------------------------------------------------------------------------
-- 2. DEPOSITS (CRYPTO & FUNDING TRACKING)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.deposits (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    asset_code VARCHAR(10) NOT NULL CHECK (asset_code IN ('USDT', 'USDC', 'USD')),
    network VARCHAR(20) NOT NULL CHECK (network IN ('TRC20', 'BEP20', 'ERC20', 'VISA_DIRECT')),
    tx_hash VARCHAR(128) UNIQUE,
    deposit_address VARCHAR(128),
    gross_amount NUMERIC(18,4) NOT NULL CHECK (gross_amount > 0),
    network_fee NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
    safipay_fee NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
    net_credited_usd NUMERIC(18,4) NOT NULL CHECK (net_credited_usd >= 0),
    confirmations INT NOT NULL DEFAULT 0,
    required_confirmations INT NOT NULL DEFAULT 1,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING' CHECK (status IN ('PENDING', 'CONFIRMING', 'PROCESSING', 'COMPLETED', 'FAILED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_deposits_user_id ON public.deposits(user_id);
CREATE INDEX IF NOT EXISTS idx_deposits_status ON public.deposits(status);

-- ------------------------------------------------------------------------------
-- 3. INTERNAL TRANSFERS (P2P LEDGER AUDIT)
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.internal_transfers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    sender_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    recipient_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    amount_usd NUMERIC(18,4) NOT NULL CHECK (amount_usd > 0),
    fee_usd NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
    note TEXT,
    reference_code VARCHAR(32) UNIQUE NOT NULL,
    idempotency_key VARCHAR(128) UNIQUE NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'COMPLETED' CHECK (status IN ('PENDING', 'COMPLETED', 'FAILED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_internal_transfers_sender ON public.internal_transfers(sender_id);
CREATE INDEX IF NOT EXISTS idx_internal_transfers_recipient ON public.internal_transfers(recipient_id);

-- ------------------------------------------------------------------------------
-- 4. VISA DIRECT TRANSACTIONS
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.visa_direct_transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    card_id UUID REFERENCES public.virtual_cards(id) ON DELETE SET NULL,
    direction VARCHAR(10) NOT NULL CHECK (direction IN ('INBOUND', 'OUTBOUND')),
    destination_card_last4 CHAR(4),
    recipient_name TEXT,
    gross_amount_usd NUMERIC(18,4) NOT NULL CHECK (gross_amount_usd > 0),
    fee_usd NUMERIC(18,4) NOT NULL DEFAULT 0.0000,
    net_amount_usd NUMERIC(18,4) NOT NULL,
    currency VARCHAR(5) NOT NULL DEFAULT 'USD',
    provider_ref VARCHAR(128) UNIQUE,
    status VARCHAR(20) NOT NULL DEFAULT 'PROCESSING' CHECK (status IN ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_visa_direct_user ON public.visa_direct_transactions(user_id);

-- ------------------------------------------------------------------------------
-- 5. NOTIFICATIONS CENTER
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    category VARCHAR(24) NOT NULL CHECK (category IN (
        'ACCOUNT', 'VERIFICATION', 'DEPOSITS', 'TRANSFERS',
        'CARD_ACTIVITY', 'SECURITY', 'IMPORTANT_NOTICES'
    )),
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    route TEXT,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON public.notifications(user_id);
CREATE INDEX IF NOT EXISTS idx_notifications_unread ON public.notifications(user_id, is_read);

-- ------------------------------------------------------------------------------
-- 6. SUPPORT TICKETS
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.support_tickets (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    ticket_ref VARCHAR(24) UNIQUE NOT NULL,
    subject TEXT NOT NULL,
    category VARCHAR(32) NOT NULL CHECK (category IN ('KYC', 'CARDS', 'DEPOSITS', 'TRANSFERS', 'SECURITY', 'GENERAL')),
    description TEXT NOT NULL,
    attachment_r2_key TEXT,
    status VARCHAR(20) NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_support_tickets_user ON public.support_tickets(user_id);

-- ------------------------------------------------------------------------------
-- 7. WEBHOOK EVENTS, AUDIT LOGS & COMPLIANCE EVENTS
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.webhook_events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    provider VARCHAR(32) NOT NULL DEFAULT 'KTAP',
    event_type VARCHAR(64) NOT NULL,
    external_event_id VARCHAR(128) UNIQUE,
    payload JSONB NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'PROCESSED',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.audit_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    actor_id UUID,
    actor_role VARCHAR(32) DEFAULT 'USER',
    action VARCHAR(64) NOT NULL,
    target_table VARCHAR(64),
    target_id UUID,
    details JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.compliance_events (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES public.users_profile(id) ON DELETE CASCADE,
    event_type VARCHAR(48) NOT NULL,
    severity VARCHAR(16) NOT NULL CHECK (severity IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    description TEXT NOT NULL,
    resolved BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Extend users_profile for extra KYC fields (nationality, city, postal_code, phone_verified, email_verified)
ALTER TABLE public.users_profile
    ADD COLUMN IF NOT EXISTS first_name TEXT,
    ADD COLUMN IF NOT EXISTS last_name TEXT,
    ADD COLUMN IF NOT EXISTS nationality VARCHAR(64),
    ADD COLUMN IF NOT EXISTS city TEXT,
    ADD COLUMN IF NOT EXISTS postal_code VARCHAR(24),
    ADD COLUMN IF NOT EXISTS email_verified BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS phone_verified BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS two_factor_enabled BOOLEAN NOT NULL DEFAULT FALSE;

DROP TRIGGER IF EXISTS on_profile_created_assets ON public.users_profile;
CREATE TRIGGER on_profile_created_assets
    AFTER INSERT ON public.users_profile
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user_assets();

-- ------------------------------------------------------------------------------
-- 8. ROW LEVEL SECURITY POLICIES FOR V2 TABLES
-- ------------------------------------------------------------------------------
ALTER TABLE public.wallet_balances ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.deposits ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.internal_transfers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.visa_direct_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.webhook_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.compliance_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own wallet balances" ON public.wallet_balances;
CREATE POLICY "Users can view own wallet balances" ON public.wallet_balances
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can view own deposits" ON public.deposits;
CREATE POLICY "Users can view own deposits" ON public.deposits
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can view own transfers" ON public.internal_transfers;
CREATE POLICY "Users can view own transfers" ON public.internal_transfers
    FOR SELECT USING (auth.uid() = sender_id OR auth.uid() = recipient_id);

DROP POLICY IF EXISTS "Users can view own visa direct txs" ON public.visa_direct_transactions;
CREATE POLICY "Users can view own visa direct txs" ON public.visa_direct_transactions
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can view own notifications" ON public.notifications;
CREATE POLICY "Users can view own notifications" ON public.notifications
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can update own notifications" ON public.notifications;
CREATE POLICY "Users can update own notifications" ON public.notifications
    FOR UPDATE USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can view own support tickets" ON public.support_tickets;
CREATE POLICY "Users can view own support tickets" ON public.support_tickets
    FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can create own support tickets" ON public.support_tickets;
CREATE POLICY "Users can create own support tickets" ON public.support_tickets
    FOR INSERT WITH CHECK (auth.uid() = user_id);

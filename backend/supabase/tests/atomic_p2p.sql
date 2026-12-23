-- Run with psql in a fresh disposable database only.
\set ON_ERROR_STOP on
DO $$ BEGIN
 IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='anon') THEN CREATE ROLE anon; END IF;
 IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='authenticated') THEN CREATE ROLE authenticated; END IF;
 IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname='service_role') THEN CREATE ROLE service_role; END IF;
END $$;
CREATE SCHEMA auth;
CREATE TABLE auth.users(id uuid PRIMARY KEY);
CREATE EXTENSION "uuid-ossp";
CREATE FUNCTION public.account_is_restricted(uuid) RETURNS boolean LANGUAGE sql AS 'SELECT false';
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql AS
  $$ SELECT nullif(current_setting('test.user_id',true),'')::uuid $$;
GRANT USAGE ON SCHEMA auth TO authenticated;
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
CREATE TABLE IF NOT EXISTS public.user_wallets (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID UNIQUE NOT NULL REFERENCES public.users_profile(id) ON DELETE CASCADE,
    available_balance NUMERIC(18,4) NOT NULL DEFAULT 0.0000 CHECK (available_balance >= 0),
    currency VARCHAR(5) NOT NULL DEFAULT 'USD',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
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
\ir ../migrations/020_atomic_p2p.sql
INSERT INTO auth.users SELECT md5(i::text)::uuid FROM generate_series(1,3) i;
INSERT INTO users_profile(id,safipay_tag,email)
 SELECT md5(i::text)::uuid,'tag_'||i,'user'||i||'@example.test' FROM generate_series(1,3) i;
INSERT INTO user_wallets(user_id,available_balance) SELECT id,100 FROM auth.users;
INSERT INTO payment_requests(id,requester_id,payer_id,payer_safi_tag,amount)
 VALUES(md5('req')::uuid,md5('2')::uuid,md5('1')::uuid,'tag_1',10.01);
SET ROLE authenticated;
DO $$ BEGIN
 PERFORM set_config('test.user_id',md5('3'),true);
 ASSERT (SELECT count(*)=0 FROM payment_requests);
 ASSERT (SELECT count(*)=0 FROM safipay_requester(md5('req')::uuid));
 PERFORM set_config('test.user_id',md5('1'),true);
 ASSERT (SELECT count(*)=1 FROM payment_requests);
 ASSERT (SELECT safipay_tag='tag_2' FROM safipay_requester(md5('req')::uuid));
 BEGIN
  UPDATE payment_requests SET status='PAID';
  ASSERT false;
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
DO $$
DECLARE
 a uuid := md5('1')::uuid;
 b uuid := md5('2')::uuid;
 k uuid := gen_random_uuid();
 req uuid := md5('req')::uuid;
 receipt jsonb;
BEGIN
 ASSERT NOT has_function_privilege('authenticated','public.safipay_transfer_usd(uuid,text,numeric,text,uuid,uuid,uuid)','execute');
 receipt := safipay_transfer_usd(a,'user2@example.test',10.01,null,k,b,req);
 ASSERT receipt = safipay_transfer_usd(a,'user2@example.test',10.01,null,k,b,req);
 ASSERT (SELECT status='PAID' FROM payment_requests WHERE id=req);
 ASSERT (SELECT available_balance=89.99 FROM user_wallets WHERE user_id=a);
 ASSERT (SELECT available_balance=110.01 FROM user_wallets WHERE user_id=b);
 BEGIN
  PERFORM safipay_transfer_usd(a,'tag_2',10.01,null,gen_random_uuid(),b,req);
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM='Payment request is no longer pending'; END;
 BEGIN
  PERFORM safipay_transfer_usd(a,'user2@example.test',11,null,k,b,req);
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM='Transfer details changed'; END;
 BEGIN
  PERFORM safipay_transfer_usd(a,'tag_2',90,null,gen_random_uuid());
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Insufficient%'; END;
 BEGIN
  PERFORM safipay_transfer_usd(a,'tag_2',1.001,null,gen_random_uuid());
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM='Invalid transfer details'; END;
 BEGIN
  PERFORM safipay_transfer_usd(a,'tag_2',1,null,gen_random_uuid(),a);
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM='Verify the recipient again'; END;
 UPDATE user_wallets SET currency='EUR' WHERE user_id=b;
 BEGIN
  PERFORM safipay_transfer_usd(a,'tag_2',5,null,gen_random_uuid());
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM='Recipient wallet unavailable'; END;
 UPDATE user_wallets SET currency='USD' WHERE user_id=b;
 ASSERT (SELECT available_balance=89.99 FROM user_wallets WHERE user_id=a);
 ASSERT (SELECT count(*)=2 AND count(DISTINCT tx_group_id)=1 FROM ledger_entries);
END $$;

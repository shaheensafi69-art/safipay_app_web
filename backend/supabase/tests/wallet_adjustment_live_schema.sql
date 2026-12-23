\set ON_ERROR_STOP on
CREATE TABLE public.wallets(id uuid primary key,user_id uuid,currency_code text,available_balance numeric,updated_at timestamptz);
CREATE TABLE public.transactions(id uuid primary key,idempotency_key text unique,user_id uuid,transaction_type text,status text,source_wallet_id uuid,destination_wallet_id uuid,source_amount numeric,source_currency text,destination_amount numeric,destination_currency text,fee_amount numeric,title text,metadata jsonb,completed_at timestamptz);
CREATE TABLE public.audit_logs(user_id uuid,action text,resource_type text,resource_id text,actor_role text,details jsonb);
INSERT INTO wallets VALUES(md5('wallet')::uuid,md5('user')::uuid,'USD',100,now());
BEGIN;
\ir ../migrations/025_wallet_adjustment_live_schema.sql
DO $$
DECLARE u uuid:=md5('user')::uuid; w uuid:=md5('wallet')::uuid; a uuid:=md5('admin')::uuid; k uuid:=gen_random_uuid(); r jsonb;
BEGIN
 r:=safipay_adjust_customer_wallet(u,w,'CREDIT',5,'Correction',a,k);
 ASSERT (r->>'availableBalance')::numeric=105;
 ASSERT r=safipay_adjust_customer_wallet(u,w,'CREDIT',5,'Correction',a,k);
 BEGIN
  PERFORM safipay_adjust_customer_wallet(u,w,'DEBIT',200,'Correction',a,gen_random_uuid());
  RAISE EXCEPTION 'Expected rejection';
 EXCEPTION WHEN raise_exception THEN IF SQLERRM <> 'Insufficient balance' THEN RAISE; END IF; END;
 PERFORM safipay_adjust_customer_wallet(u,w,'DEBIT',5,'Correction',a,gen_random_uuid());
 ASSERT (SELECT available_balance=100 FROM wallets);
 ASSERT (SELECT count(*)=2 FROM transactions);
 ASSERT (SELECT count(*)=2 FROM audit_logs);
 ASSERT NOT has_function_privilege('authenticated','public.safipay_adjust_customer_wallet(uuid,uuid,text,numeric,text,uuid,uuid)','EXECUTE');
END $$;
ROLLBACK;

-- Continue in the disposable cluster initialized by atomic_p2p.sql.
\set ON_ERROR_STOP on
CREATE TABLE profiles(id uuid PRIMARY KEY, is_blacklisted boolean DEFAULT false);
INSERT INTO profiles(id) SELECT id FROM auth.users;
CREATE TABLE wallets(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),user_id uuid UNIQUE,
 available_balance numeric(18,4) CHECK (available_balance>=0),currency_code text DEFAULT 'USD',
 status text DEFAULT 'ACTIVE',updated_at timestamptz);
INSERT INTO wallets(user_id,available_balance) SELECT id,200 FROM auth.users;
CREATE TABLE cards(id uuid PRIMARY KEY,user_id uuid,last_four text,status text,updated_at timestamptz);
CREATE TABLE virtual_cards(id uuid PRIMARY KEY,user_id uuid,card_last4 text,status text,last_activity_at timestamptz);
CREATE TABLE platform_settings(id int PRIMARY KEY);
INSERT INTO platform_settings VALUES(1);
CREATE TYPE transaction_type_enum AS ENUM ('DEPOSIT','CARD_PURCHASE','WITHDRAWAL');
CREATE TYPE transaction_status_enum AS ENUM ('PENDING','COMPLETED','FAILED','PROCESSING','CANCELLED');
CREATE TABLE transactions(id uuid PRIMARY KEY,idempotency_key text UNIQUE,user_id uuid,
 transaction_type transaction_type_enum,status transaction_status_enum,
 source_wallet_id uuid,destination_wallet_id uuid,source_amount numeric,source_currency text,
 destination_amount numeric,destination_currency text,fee_amount numeric,fee_currency text,
 title text,description text,metadata jsonb,completed_at timestamptz);
CREATE TABLE notifications(user_id uuid,title text,message text,type text);
\ir ../migrations/004_crypto_withdrawals.sql
\ir ../migrations/006_card_float_balance.sql
\ir ../migrations/022_wallet_amount_guards.sql
DO $$
DECLARE
 a uuid:=md5('1')::uuid;
 b uuid:=md5('2')::uuid;
 c uuid;
 addr text:='T'||repeat('A',33);
 evm text:='0x'||repeat('b',40);
 result jsonb;
 wd uuid;
BEGIN
 PERFORM set_config('test.user_id',a::text,true);
 INSERT INTO cards(id,user_id,last_four,status) VALUES(a,a,'1234','ACTIVE');
 INSERT INTO virtual_cards(id,user_id,card_last4,status) VALUES(b,a,'2345','ACTIVE');
 FOREACH c IN ARRAY ARRAY[a,b] LOOP
  BEGIN
   PERFORM customer_card_float_transfer(c,'LOAD',0.001);
   ASSERT false;
  EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Amount must%'; END;
  result:=customer_card_float_transfer(c,'LOAD',15.55);
  ASSERT (result->>'newWalletBalance')::numeric=184.45;
  ASSERT (result->>'newCardBalance')::numeric=15.55;
  BEGIN
   PERFORM customer_card_float_transfer(c,'UNLOAD',16);
   ASSERT false;
  EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Insufficient card%'; END;
  result:=customer_card_float_transfer(c,'UNLOAD',15.55);
  ASSERT (result->>'newWalletBalance')::numeric=200;
  ASSERT (result->>'newCardBalance')::numeric=0;
 END LOOP;
 UPDATE cards SET status='FROZEN';
 BEGIN
  PERFORM customer_card_float_transfer(a,'LOAD',1);
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Active card not found%'; END;
 UPDATE wallets SET status='FROZEN' WHERE user_id=a;
 BEGIN
  PERFORM customer_card_float_transfer(b,'LOAD',1);
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'USD wallet is%'; END;
 UPDATE wallets SET status='ACTIVE' WHERE user_id=a;
 ASSERT (SELECT count(*)=4 FROM transactions);
 BEGIN
  PERFORM request_crypto_withdrawal('USDT','TRC20',addr,9);
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Minimum%'; END;
 BEGIN
  PERFORM request_crypto_withdrawal('USDT','TRC20','bad',10);
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Invalid TRON%'; END;
 result:=request_crypto_withdrawal('USDT','TRC20',addr,20,'sandbox','retry-1');
 BEGIN
  PERFORM request_crypto_withdrawal('USDT','TRC20',addr,21,'sandbox','retry-1');
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Withdrawal key%'; END;
 BEGIN
  PERFORM request_crypto_withdrawal('USDT','TRC20',addr,20.00001);
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Invalid withdrawal precision%'; END;
 wd:=(result->>'id')::uuid;
 ASSERT (result->>'net_crypto_sent')::numeric=18.90;
 ASSERT (request_crypto_withdrawal('USDT','TRC20',addr,20,'sandbox','retry-1')->>'idempotent_replay')::boolean;
 ASSERT (SELECT available_balance=180 FROM wallets WHERE user_id=a);
 PERFORM admin_resolve_crypto_withdrawal(wd,'PROCESSING');
 PERFORM admin_resolve_crypto_withdrawal(wd,'FAILED');
 ASSERT (SELECT available_balance=200 FROM wallets WHERE user_id=a);
 BEGIN
  PERFORM admin_resolve_crypto_withdrawal(wd,'FAILED');
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE '%already finalized%'; END;
 result:=request_crypto_withdrawal('USDC','ERC20',evm,25);
 ASSERT (result->>'net_crypto_sent')::numeric=19.875;
 PERFORM admin_resolve_crypto_withdrawal((result->>'id')::uuid,'COMPLETED','test-tx');
 result:=request_crypto_withdrawal('USDT','BEP20',evm,10);
 ASSERT (result->>'net_crypto_sent')::numeric=9.45;
 PERFORM admin_resolve_crypto_withdrawal((result->>'id')::uuid,'CANCELLED');
 ASSERT (SELECT available_balance=175 FROM wallets WHERE user_id=a);
 ASSERT (SELECT count(*)=3 FROM crypto_withdrawals);
 ASSERT (SELECT count(*)=7 FROM notifications);
 ASSERT (SELECT count(*)=1 FROM transactions WHERE transaction_type='WITHDRAWAL' AND status='COMPLETED');
END $$;

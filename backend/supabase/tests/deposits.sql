ALTER TABLE platform_settings ADD COLUMN crypto_topup_fee_percent numeric DEFAULT 3.25;
\ir ../migrations/021_confirmed_crypto_deposit.sql
DO $$
DECLARE
 uid uuid:=md5('1')::uuid;
 tx text:=repeat('a',64);
 before numeric;
 r jsonb;
BEGIN
 ASSERT NOT has_function_privilege('authenticated','public.post_confirmed_crypto_deposit(uuid,text,text,text,numeric)','execute');
 SELECT available_balance INTO before FROM user_wallets WHERE user_id=uid;
 r:=post_confirmed_crypto_deposit(uid,tx,'TRC20','USDT',100);
 ASSERT (r->>'netCredit')::numeric=96.75;
 ASSERT (post_confirmed_crypto_deposit(uid,upper(tx),'TRC20','USDT',100)->>'duplicate')::boolean;
 BEGIN
  PERFORM post_confirmed_crypto_deposit(uid,tx,'TRC20','USDT',40);
  ASSERT false;
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM='Conflicting deposit'; END;
 UPDATE platform_settings SET crypto_topup_fee_percent=0;
 r:=post_confirmed_crypto_deposit(uid,'0x'||repeat('c',64),'POLYGON','USDC',1.25);
 ASSERT (r->>'netCredit')::numeric=1.25;
 ASSERT (SELECT available_balance=before+98 FROM user_wallets WHERE user_id=uid);
 ASSERT NOT EXISTS (SELECT tx_group_id FROM ledger_entries GROUP BY tx_group_id
   HAVING sum(CASE WHEN entry_type='DEBIT' THEN -amount ELSE amount END)<>0);
END $$;

\set ON_ERROR_STOP on
BEGIN;
DO $$
DECLARE w uuid; u uuid := md5('1')::uuid; a uuid := md5('admin')::uuid;
 k uuid := gen_random_uuid(); r jsonb; before_bal numeric;
BEGIN
 SELECT id,available_balance INTO w,before_bal FROM public.user_wallets WHERE user_id=u;
 ASSERT w IS NOT NULL;
 r := public.safipay_admin_adjust_usd(u,w,'CREDIT',2.50,'Fixture correction',a,k);
 ASSERT (r->>'availableBalance')::numeric=before_bal+2.50;
 ASSERT r=public.safipay_admin_adjust_usd(u,w,'CREDIT',2.50,'Fixture correction',a,k);
 BEGIN
  PERFORM public.safipay_admin_adjust_usd(u,w,'DEBIT',2.50,'Fixture correction',a,k);
  RAISE EXCEPTION 'Expected changed request rejection';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Adjustment details changed' THEN RAISE; END IF;
 END;
 BEGIN
  PERFORM public.safipay_admin_adjust_usd(u,w,'DEBIT',10000,'Fixture correction',a,gen_random_uuid());
  RAISE EXCEPTION 'Expected insufficient funds';
 EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Insufficient balance' THEN RAISE; END IF;
 END;
 PERFORM public.safipay_admin_adjust_usd(u,w,'DEBIT',2.50,'Fixture reversal',a,gen_random_uuid());
 ASSERT (SELECT available_balance=before_bal FROM public.user_wallets WHERE id=w);
 ASSERT NOT has_function_privilege('authenticated','public.safipay_admin_adjust_usd(uuid,uuid,text,numeric,text,uuid,uuid)','EXECUTE');
END $$;
ROLLBACK;

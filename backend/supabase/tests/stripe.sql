\set ON_ERROR_STOP on
\ir ../migrations/023_stripe_funding.sql
DO $$
DECLARE u uuid:=md5('1')::uuid; k uuid:=gen_random_uuid(); n integer;
BEGIN
 ASSERT NOT has_table_privilege('authenticated','stripe_funding','UPDATE');
 ASSERT NOT has_table_privilege('anon','stripe_tickets','SELECT');
 INSERT INTO stripe_customers VALUES(u,false,'cus_test');
 INSERT INTO stripe_funding(id,user_id,live,customer_id,card_id,provider_card,gross,processing,commission,net,intent)
 VALUES(k,u,false,'cus_test','card','ktap',10000,300,300,9400,'pi_test');
 BEGIN
 UPDATE stripe_funding SET net=9999 WHERE id=k;
 ASSERT false;
 EXCEPTION WHEN check_violation THEN NULL; END;
 UPDATE stripe_funding SET state='loading' WHERE intent='pi_test' AND state='pending';
 ASSERT FOUND;
 UPDATE stripe_funding SET state='loading' WHERE intent='pi_test' AND state='pending';
 ASSERT NOT FOUND;
END $$;

-- Keep customer crypto records and wallet provisioning behind manual KYC approval.
-- Service-role operations (webhooks/admin) continue to bypass customer RLS.

CREATE OR REPLACE FUNCTION public.is_kyc_approved_for_wallet_access(p_user_id UUID)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT p_user_id = auth.uid() AND EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = p_user_id
      AND UPPER(COALESCE(p.kyc_status, '')) IN ('APPROVED', 'VERIFIED')
  );
$$;

REVOKE ALL ON FUNCTION public.is_kyc_approved_for_wallet_access(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_kyc_approved_for_wallet_access(UUID) TO authenticated;

DROP POLICY IF EXISTS "Users read own deposit addresses" ON public.wallet_deposit_addresses;
CREATE POLICY "Approved users read own deposit addresses"
  ON public.wallet_deposit_addresses FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users read own wallet assets" ON public.wallet_assets;
CREATE POLICY "Approved users read own wallet assets"
  ON public.wallet_assets FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users read own deposits" ON public.wallet_deposits;
CREATE POLICY "Approved users read own deposits"
  ON public.wallet_deposits FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users read own withdrawals" ON public.wallet_withdrawals;
CREATE POLICY "Approved users read own withdrawals"
  ON public.wallet_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users read own wallet txs" ON public.wallet_transactions;
CREATE POLICY "Approved users read own wallet txs"
  ON public.wallet_transactions FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users read own card funding links" ON public.wallet_card_funding_links;
CREATE POLICY "Approved users read own card funding links"
  ON public.wallet_card_funding_links FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

DROP POLICY IF EXISTS "Users can view own crypto withdrawals" ON public.crypto_withdrawals;
CREATE POLICY "Approved users can view own crypto withdrawals"
  ON public.crypto_withdrawals FOR SELECT
  USING (auth.uid() = user_id AND public.is_kyc_approved_for_wallet_access(user_id));

CREATE OR REPLACE FUNCTION public.require_approved_kyc_for_crypto_withdrawal()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = NEW.user_id
      AND UPPER(COALESCE(p.kyc_status, '')) IN ('APPROVED', 'VERIFIED')
  ) THEN
    RAISE EXCEPTION 'KYC approval is required before requesting a crypto withdrawal.';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS require_approved_kyc_for_crypto_withdrawal
  ON public.crypto_withdrawals;
CREATE TRIGGER require_approved_kyc_for_crypto_withdrawal
  BEFORE INSERT ON public.crypto_withdrawals
  FOR EACH ROW EXECUTE FUNCTION public.require_approved_kyc_for_crypto_withdrawal();

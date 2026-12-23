# SafiPay funding deployment

The admin_panel folder is a separate Git repository. Deploy both components together.
Use a private staging database with the existing SafiPay schema and migration
023_stripe_funding.sql. Run tests/run_atomic_p2p.sh against its disposable cluster
and node --test tests/stripe-funding.cjs from admin_panel.

## Environment

Local Next.js reads admin_panel/.env for Stripe, Ktap and Tatum. Existing Supabase
and unrelated credentials remain in .env.local. Hostinger does not inherit local
files. Add the corresponding values individually under the Node site's Environment
variables. Never upload either environment file into the website document root.
Do not replace an existing vault encryption key or fall back to a newly generated
value for encrypted shares. Use a separate webhook signing secret for each endpoint
and mode. Rotate compromised secrets and inspect Stripe API logs.

1. Deploy safipay-server.zip at adminpanelmanage.safipay.net with Node 24, npm ci,
   npm run build and npm start. Start with STRIPE_MODE=disabled.
2. Configure a Stripe test endpoint at https://adminpanelmanage.safipay.net/api/stripe-webhook
   with snapshot events payment_intent.succeeded, charge.refunded and
   charge.dispute.created. Only this endpoint's signing secret belongs here.
3. Set STRIPE_MODE=test, test secret and publishable keys, webhook secret,
   STRIPE_CARD_FUNDING_ENABLED=true and STRIPE_KTAP_LIVE_ENABLED=false.
   The test path stops at test_paid. No production card load occurs.
4. Register the payment domain for supported wallets. Verify the form on eligible devices,
   including cancellation, decline, 3DS and repeated webhooks. Install the web zip
   at web.safipay.net with .htaccess. Rebuild and sign native apps for release.
5. The card fee is 600 basis points total, with 300 allocated for processing and the
   remainder for SafiPay. Actual fees are recorded if the balance transaction is
   available. Reconcile missing actual fees from Stripe. Defaults are USD 10–1000.
6. Obtain processor approval for card funding and any fees. Only after independent
   staging validation, set live credentials and mode, verify KTAP_ENV=production
   and explicitly enable STRIPE_KTAP_LIVE_ENABLED. Verify Ktap fees and liquidity.
7. Enable STRIPE_ONRAMP_ENABLED separately only with approved Stripe Onramp access,
   supported users and confirmed native USDC Polygon support. Verify Tatum network,
   webhook HMAC, subscription and address. The onramp quote controls purchase fees.
   Normal Tatum deposit fees may apply. This route does not also load a card.

## Reconciliation

Monitor stripe_funding rows in review, loading older than five minutes and pending
payments with successful Stripe charges. Compare intent and charge against Stripe
and the provider key stripe_<order UUID> against Ktap. A delayed or missing response
must never trigger a blind second load. Refunds and disputes require human
reconciliation. No automated clawback is implemented. Investigate stale pending
orders and expire past tickets. Stop new payments before disabling the webhook.

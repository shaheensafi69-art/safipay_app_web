# SafiPay transfer checks

Run `./run_atomic_p2p.sh` as a regular user with PostgreSQL tools on PATH.
The script starts a private, disposable PostgreSQL cluster using a Unix socket.
It copies no customer records and connects to no application environment.

The fixture uses the core wallet and ledger definitions from migration 001,
a minimal auth schema and a stub for account restrictions. The tests exercise
request visibility, rejection of direct paid status changes, amount precision,
recipient mismatch, duplicate request settlement, rollback after a failed
credit, repeated submissions and competing withdrawals. They also check
wallet totals and the balance of each ledger group.

## Release sequence

1. Compare staging schema with migration 020. Existing payment_requests tables
   retain their own policies and grants. Check that payer and requester IDs
   reference the same identities as users_profile, that status and updated_at
   exist, and that only the trusted settlement path can mark a request paid.
2. Apply migration 020 on staging, then deploy the p2p-transfer function there.
   Check the real account_is_restricted function, frozen accounts, service_role
   grants and the authenticated recipient lookup using test accounts.
3. Exercise a transfer and a payment request from the new Flutter client.
   Simulate a lost response and retry from the same review. Check that the
   transaction ID stays the same and that only two ledger legs exist.
4. Verify behavior on older clients before releasing. An older client without
   a retry key gets a new key per HTTP request. The new review keeps its key
   in memory only. Reconcile activity before starting a new transfer if the
   outcome is unknown.

The local suite does not validate production policies, provider callbacks,
device biometrics or external settlement. Restoring an older function that
writes the two balances separately would remove the atomicity guarantee.

## Local financial regression checks

The PostgreSQL script also runs wallet_modules.sql and deposits.sql. These
cover card load and unload, withdrawal limits and retries, refunds, settlement,
fees, and balanced deposit entries. Run `node --test tests/financial_edges.cjs`
from backend/supabase with Node 24 to test the TypeScript handlers against
in-memory service fixtures. No provider or customer account is involved.

Apply migrations 020, 021 and 022 in sequence in a disposable staging database
before using the corresponding functions. The deposit handler is internal and
requires a trusted service that has already verified the event. Visa Direct
requires SAFIPAY_VISA_SANDBOX=true for a simulation and never moves money.

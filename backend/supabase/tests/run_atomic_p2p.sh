#!/usr/bin/env bash
# Local-only fixture. All SQL is run against a new private Unix-socket cluster.
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d /tmp/safipay-pg.XXXXXXXX)
cleanup() {
  if [[ -f "$work/data/postmaster.pid" ]]; then
    pg_ctl -D "$work/data" -m fast stop >/dev/null || return
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT
unset PGSERVICE PGHOSTADDR PGUSER
export PGHOST="$work" PGDATABASE=postgres PGPORT=55473
initdb -D "$work/data" -A trust --no-locale -E UTF8 >/dev/null
pg_ctl -D "$work/data" -o "-h '' -k $work -p $PGPORT" -l "$work/log" start >/dev/null
psql -X -q -v ON_ERROR_STOP=1 -f atomic_p2p.sql
psql -X -q -v ON_ERROR_STOP=1 -f wallet_modules.sql
seq 16 | xargs -P 8 -I% psql -XAt -v ON_ERROR_STOP=1 -c \
  "SELECT safipay_transfer_usd(md5('1')::uuid,'tag_2',2,null,md5('same')::uuid)->>'transactionId'" >"$work/results"
[[ $(sort -u "$work/results" | wc -l) -eq 1 && $(wc -l <"$work/results") -eq 16 ]]
seq 16 | xargs -P 8 -I% psql -Xq -v ON_ERROR_STOP=1 -c \
  "DO \$\$ BEGIN
   PERFORM safipay_transfer_usd(md5('1')::uuid,'tag_2',10,null,md5('race%')::uuid);
   EXCEPTION WHEN raise_exception THEN
     IF SQLERRM <> 'Insufficient balance or unavailable wallet' THEN RAISE; END IF;
   END \$\$;"
psql -Xq -v ON_ERROR_STOP=1 <<'SQL'
DO $$ BEGIN
 ASSERT (SELECT sum(available_balance)=300 AND min(available_balance)=7.99 FROM user_wallets);
 ASSERT (SELECT count(*)=20 AND count(DISTINCT tx_group_id)=10 FROM ledger_entries);
 ASSERT NOT EXISTS (SELECT tx_group_id FROM ledger_entries GROUP BY tx_group_id
   HAVING count(*)<>2 OR sum(CASE WHEN entry_type='DEBIT' THEN -amount ELSE amount END)<>0);
END $$;
SQL
psql -X -q -v ON_ERROR_STOP=1 -f deposits.sql
psql -X -q -v ON_ERROR_STOP=1 -f stripe.sql
echo 'P2P, concurrency, card float, withdrawals and deposit tests passed.'

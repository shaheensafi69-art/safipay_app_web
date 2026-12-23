begin;
create table public.stripe_customers (
 user_id uuid references auth.users(id) not null, live boolean not null,
 customer_id text unique not null, primary key(user_id,live)
);
create table public.stripe_funding (
 id uuid primary key, user_id uuid not null, live boolean not null,
 customer_id text not null references public.stripe_customers(customer_id),
 card_id text not null, provider_card text not null,
 gross integer not null check(gross between 1000 and 99999999),
 processing integer not null, commission integer not null, net integer not null,
 intent text unique, charge text unique, actual_fee integer, fee_currency text,
 state text not null default 'pending' check(state in ('pending','loading','credited','review','test_paid','cancelled')),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check (processing=(gross*3+50)/100 and commission=(gross*6+50)/100-processing and net=gross-processing-commission)
);
create table public.stripe_tickets (
 digest text primary key, user_id uuid not null, live boolean not null,
 funding_id uuid references public.stripe_funding(id), crypto_session text unique,
 expires_at timestamptz not null default now()+interval '10 minutes',
 check(num_nonnulls(funding_id,crypto_session)=1)
);
alter table public.stripe_customers enable row level security;
alter table public.stripe_funding enable row level security;
alter table public.stripe_tickets enable row level security;
revoke all on public.stripe_customers,public.stripe_funding,public.stripe_tickets from public,anon,authenticated;
grant select,insert,update,delete on public.stripe_customers,public.stripe_funding,public.stripe_tickets to service_role;
create policy stripe_history on public.stripe_funding for select to authenticated
 using (live and user_id=auth.uid() and state in ('loading','credited','review'));
grant select(user_id,net,state,created_at) on public.stripe_funding to authenticated;
commit;

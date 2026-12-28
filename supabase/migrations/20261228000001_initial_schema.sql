create extension if not exists pgcrypto;

create or replace function public.is_valid_stellar_address(addr text)
returns boolean
language sql
immutable
as $$
  select addr is not null and addr ~ '^G[A-Z2-7]{55}$';
$$;

create or replace function public.current_wallet_address()
returns text
language sql
stable
as $$
  select nullif(
    coalesce(
      current_setting('request.jwt.claims', true)::jsonb ->> 'wallet_address',
      current_setting('request.jwt.claim.wallet_address', true)
    ),
    ''
  );
$$;

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create table public.profiles (
  wallet_address text primary key
    check (public.is_valid_stellar_address(wallet_address)),
  display_name text
    check (display_name is null or char_length(btrim(display_name)) between 1 and 64),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger profiles_touch_updated_at
  before update on public.profiles
  for each row execute function public.touch_updated_at();

create table public.requests (
  id uuid primary key default gen_random_uuid(),
  chain_request_id text not null unique
    check (chain_request_id ~ '^[0-9a-fA-F]{64}$'),
  requester_wallet text not null
    check (public.is_valid_stellar_address(requester_wallet)),
  title text not null
    check (char_length(btrim(title)) between 3 and 120),
  question text not null
    check (char_length(btrim(question)) between 5 and 500),
  category text not null
    check (category in ('shop_open', 'road_access', 'service_counter', 'item_availability', 'other')),
  place_name text not null
    check (char_length(btrim(place_name)) between 2 and 160),
  location_description text
    check (location_description is null or char_length(location_description) <= 500),
  latitude double precision
    check (latitude is null or (latitude >= -90 and latitude <= 90)),
  longitude double precision
    check (longitude is null or (longitude >= -180 and longitude <= 180)),
  radius_meters integer
    check (radius_meters is null or (radius_meters >= 1 and radius_meters <= 50000)),
  reward_stroops bigint not null
    check (reward_stroops > 0 and reward_stroops <= 10000000000000),
  expires_at timestamptz not null,
  metadata_hash text not null
    check (metadata_hash ~ '^[0-9a-fA-F]{64}$'),
  status text not null default 'DRAFT'
    check (status in (
      'DRAFT', 'FUNDING_PENDING', 'OPEN', 'EXPIRED', 'PAYOUT_PENDING', 'PAID',
      'REFUND_PENDING', 'REFUNDED', 'FUNDING_FAILED', 'PAYOUT_FAILED',
      'REFUND_FAILED', 'RECONCILIATION_REQUIRED'
    )),
  contract_id text
    check (contract_id is null or contract_id ~ '^C[A-Z2-7]{55}$'),
  funding_tx_hash text
    check (funding_tx_hash is null or funding_tx_hash ~ '^[0-9a-fA-F]{64}$'),
  payout_tx_hash text
    check (payout_tx_hash is null or payout_tx_hash ~ '^[0-9a-fA-F]{64}$'),
  refund_tx_hash text
    check (refund_tx_hash is null or refund_tx_hash ~ '^[0-9a-fA-F]{64}$'),
  selected_submission_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index requests_status_expires_at_idx on public.requests (status, expires_at);
create index requests_requester_wallet_idx on public.requests (requester_wallet);
create index requests_reward_stroops_idx on public.requests (reward_stroops desc);

create trigger requests_touch_updated_at
  before update on public.requests
  for each row execute function public.touch_updated_at();

create or replace function public.protect_chain_state()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    if new.status not in ('DRAFT', 'FUNDING_PENDING')
      or new.reward_stroops is distinct from old.reward_stroops
      or new.expires_at is distinct from old.expires_at
      or new.metadata_hash is distinct from old.metadata_hash
      or new.contract_id is distinct from old.contract_id
      or new.funding_tx_hash is distinct from old.funding_tx_hash
      or new.payout_tx_hash is distinct from old.payout_tx_hash
      or new.refund_tx_hash is distinct from old.refund_tx_hash
      or new.selected_submission_id is distinct from old.selected_submission_id
      or new.requester_wallet is distinct from old.requester_wallet then
      raise exception 'only service_role may set chain-confirmed or immutable request state';
    end if;
  end if;
  return new;
end;
$$;

create trigger requests_protect_chain_state
  before update on public.requests
  for each row execute function public.protect_chain_state();

create or replace function public.protect_request_insert_chain_fields()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    new.contract_id := null;
    new.funding_tx_hash := null;
    new.payout_tx_hash := null;
    new.refund_tx_hash := null;
    new.selected_submission_id := null;
  end if;
  return new;
end;
$$;

create trigger requests_protect_chain_fields_insert
  before insert on public.requests
  for each row execute function public.protect_request_insert_chain_fields();

create table public.submissions (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.requests(id) on delete cascade,
  contributor_wallet text not null
    check (public.is_valid_stellar_address(contributor_wallet)),
  answer text not null
    check (char_length(btrim(answer)) between 1 and 300),
  explanation text not null
    check (char_length(btrim(explanation)) between 5 and 1500),
  additional_note text
    check (additional_note is null or char_length(additional_note) <= 500),
  location_shared boolean not null default false,
  latitude double precision
    check (latitude is null or (latitude >= -90 and latitude <= 90)),
  longitude double precision
    check (longitude is null or (longitude >= -180 and longitude <= 180)),
  client_captured_at timestamptz,
  submitted_at timestamptz not null default now(),
  status text not null default 'SUBMITTED'
    check (status in ('SUBMITTED', 'SELECTED', 'NOT_SELECTED', 'PAID')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (request_id, contributor_wallet),
  check (
    (not location_shared and latitude is null and longitude is null)
    or (location_shared and latitude is not null and longitude is not null)
  )
);

create index submissions_request_id_idx on public.submissions (request_id);
create index submissions_contributor_wallet_idx on public.submissions (contributor_wallet);

create trigger submissions_touch_updated_at
  before update on public.submissions
  for each row execute function public.touch_updated_at();

create or replace function public.protect_submission_server_fields()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    new.submitted_at := now();
    new.status := 'SUBMITTED';
  end if;
  return new;
end;
$$;

create trigger submissions_protect_server_fields
  before insert on public.submissions
  for each row execute function public.protect_submission_server_fields();

alter table public.requests
  add constraint requests_selected_submission_fk
  foreign key (selected_submission_id) references public.submissions(id);

create table public.evidence_files (
  id uuid primary key default gen_random_uuid(),
  submission_id uuid not null references public.submissions(id) on delete cascade,
  storage_path text not null unique
    check (storage_path ~ '^evidence/[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}\.(jpg|jpeg|png|webp)$'),
  mime_type text not null
    check (mime_type in ('image/jpeg', 'image/png', 'image/webp')),
  file_size_bytes bigint not null
    check (file_size_bytes > 0 and file_size_bytes <= 5242880),
  created_at timestamptz not null default now()
);

create index evidence_files_submission_id_idx on public.evidence_files (submission_id);

create table public.chain_transactions (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.requests(id) on delete cascade,
  operation text not null
    check (operation in ('FUND', 'PAYOUT', 'REFUND')),
  tx_hash text not null unique
    check (tx_hash ~ '^[0-9a-fA-F]{64}$'),
  status text not null default 'SUBMITTED'
    check (status in ('SUBMITTED', 'CONFIRMED', 'FAILED', 'UNKNOWN')),
  ledger bigint
    check (ledger is null or ledger >= 0),
  error_message text
    check (error_message is null or char_length(error_message) <= 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index chain_transactions_request_id_idx on public.chain_transactions (request_id);

create trigger chain_transactions_touch_updated_at
  before update on public.chain_transactions
  for each row execute function public.touch_updated_at();

create table public.wallet_auth_challenges (
  id uuid primary key default gen_random_uuid(),
  wallet_address text not null
    check (public.is_valid_stellar_address(wallet_address)),
  nonce text not null unique
    check (char_length(nonce) between 16 and 128),
  message text not null,
  expires_at timestamptz not null,
  consumed_at timestamptz,
  created_at timestamptz not null default now()
);

create index wallet_auth_challenges_wallet_idx
  on public.wallet_auth_challenges (wallet_address, expires_at);

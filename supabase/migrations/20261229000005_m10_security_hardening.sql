create or replace function public.current_wallet_address()
returns text
language sql
stable
as $$
  select nullif(
    coalesce(
      nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'wallet_address',
      nullif(current_setting('request.jwt.claim.wallet_address', true), '')
    ),
    ''
  );
$$;

create or replace function public.protect_chain_state()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    if old.status <> 'DRAFT'
      or new.status <> 'DRAFT'
      or new.id is distinct from old.id
      or new.chain_request_id is distinct from old.chain_request_id
      or new.requester_wallet is distinct from old.requester_wallet
      or new.title is distinct from old.title
      or new.question is distinct from old.question
      or new.category is distinct from old.category
      or new.place_name is distinct from old.place_name
      or new.location_description is distinct from old.location_description
      or new.latitude is distinct from old.latitude
      or new.longitude is distinct from old.longitude
      or new.radius_meters is distinct from old.radius_meters
      or new.reward_stroops is distinct from old.reward_stroops
      or new.expires_at is distinct from old.expires_at
      or new.metadata_hash is distinct from old.metadata_hash
      or new.contract_id is distinct from old.contract_id
      or new.funding_tx_hash is distinct from old.funding_tx_hash
      or new.payout_tx_hash is distinct from old.payout_tx_hash
      or new.refund_tx_hash is distinct from old.refund_tx_hash
      or new.selected_submission_id is distinct from old.selected_submission_id
      or new.last_synced_at is distinct from old.last_synced_at
      or new.created_at is distinct from old.created_at then
      raise exception 'clients may not change status or hashed/chain-confirmed request fields';
    end if;
  end if;
  return new;
end;
$$;

create or replace function public.protect_request_insert_chain_fields()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    new.status := 'DRAFT';
    new.created_at := now();
    new.contract_id := null;
    new.funding_tx_hash := null;
    new.payout_tx_hash := null;
    new.refund_tx_hash := null;
    new.selected_submission_id := null;
    new.last_synced_at := null;
  end if;
  return new;
end;
$$;

revoke all on all tables in schema public from anon, authenticated;
alter default privileges for role postgres in schema public
  revoke all on tables from anon, authenticated, public;
alter default privileges for role postgres in schema public
  revoke all on functions from public, anon, authenticated;

revoke all on function public.touch_updated_at() from public, anon, authenticated;
revoke all on function public.protect_chain_state() from public, anon, authenticated;
revoke all on function public.protect_request_insert_chain_fields() from public, anon, authenticated;
revoke all on function public.protect_submission_server_fields() from public, anon, authenticated;

grant select on public.requests to anon, authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select, insert on public.submissions to authenticated;
grant select, insert on public.evidence_files to authenticated;

drop policy if exists requests_insert_own_draft on public.requests;
drop policy if exists requests_update_own_draft on public.requests;

alter table public.requests
  add constraint requests_lat_lng_pair_check
  check ((latitude is null) = (longitude is null));

alter table public.requests
  add constraint requests_expires_at_window_check
  check (expires_at > created_at and expires_at <= created_at + interval '30 days');

alter table public.submissions
  add constraint submissions_id_request_id_uniq unique (id, request_id);

alter table public.requests
  drop constraint if exists requests_selected_submission_fk;

alter table public.requests
  add constraint requests_selected_submission_fk
  foreign key (selected_submission_id, id)
  references public.submissions (id, request_id);

create unique index if not exists chain_transactions_one_active_op_idx
  on public.chain_transactions (request_id, operation)
  where status in ('SUBMITTED', 'UNKNOWN', 'CONFIRMED');

create or replace function public.evidence_submission_id(object_name text)
returns uuid
language plpgsql
immutable
as $$
declare
  parts text[];
  uuid_body text := '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}';
begin
  parts := string_to_array(object_name, '/');
  if array_length(parts, 1) <> 3 or parts[1] <> 'evidence'
    or parts[2] !~ ('^' || uuid_body || '$')
    or parts[3] !~ ('^' || uuid_body || '\.(jpg|jpeg|png|webp)$') then
    return null;
  end if;
  return parts[2]::uuid;
exception when invalid_text_representation then
  return null;
end;
$$;

create or replace function public.can_upload_evidence(submission_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.submissions s
    join public.requests r on r.id = s.request_id
    where s.id = submission_uuid
      and s.contributor_wallet = public.current_wallet_address()
      and s.status = 'SUBMITTED'
      and r.status = 'OPEN'
      and r.expires_at > now()
  );
$$;

grant execute on function public.can_upload_evidence(uuid) to anon, authenticated;

drop policy if exists evidence_storage_insert on storage.objects;

create policy evidence_storage_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'evidence'
    and public.can_upload_evidence(public.evidence_submission_id(name))
  );

drop policy if exists evidence_files_insert_own_submission on public.evidence_files;

create policy evidence_files_insert_own_submission on public.evidence_files
  for insert to authenticated
  with check (public.can_upload_evidence(submission_id));

alter table public.evidence_files
  drop constraint if exists evidence_files_storage_path_check;

alter table public.evidence_files
  add constraint evidence_files_storage_path_check
  check (storage_path ~ '^evidence/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}/[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\.(jpg|jpeg|png|webp)$');

alter table public.evidence_files
  add constraint evidence_files_path_matches_submission_check
  check ((split_part(storage_path, '/', 2))::uuid = submission_id);

alter table public.evidence_files
  add constraint evidence_files_mime_matches_ext_check
  check (
    (mime_type = 'image/png' and storage_path ~ '\.png$')
    or (mime_type = 'image/webp' and storage_path ~ '\.webp$')
    or (mime_type = 'image/jpeg' and storage_path ~ '\.(jpg|jpeg)$')
  );

create or replace function public.verify_evidence_storage_object()
returns trigger
language plpgsql
security definer
set search_path = public, storage
as $$
declare
  object_metadata jsonb;
  file_count integer;
begin
  perform pg_advisory_xact_lock(hashtext(new.submission_id::text));

  select count(*) into file_count
  from public.evidence_files
  where submission_id = new.submission_id;

  if file_count >= 5 then
    raise exception 'evidence file limit reached for this submission';
  end if;

  select metadata into object_metadata
  from storage.objects
  where bucket_id = 'evidence' and name = new.storage_path;

  if object_metadata is null then
    raise exception 'evidence storage object must exist before registering metadata';
  end if;

  new.file_size_bytes := (object_metadata ->> 'size')::bigint;
  new.mime_type := object_metadata ->> 'mimetype';
  return new;
end;
$$;

revoke all on function public.verify_evidence_storage_object() from public, anon, authenticated;

create trigger evidence_files_verify_storage_object
  before insert on public.evidence_files
  for each row execute function public.verify_evidence_storage_object();

create or replace function public.owns_request(request_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.requests
    where id = request_uuid
      and requester_wallet = public.current_wallet_address()
  );
$$;

create or replace function public.owns_submission(submission_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.submissions
    where id = submission_uuid
      and contributor_wallet = public.current_wallet_address()
  );
$$;

create or replace function public.can_read_submission(submission_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.owns_submission(submission_uuid)
    or public.owns_request((
      select request_id from public.submissions where id = submission_uuid
    ));
$$;

create or replace function public.evidence_submission_id(object_name text)
returns uuid
language plpgsql
immutable
as $$
declare
  parts text[];
  submission_uuid text;
begin
  parts := string_to_array(object_name, '/');
  if array_length(parts, 1) <> 3 or parts[1] <> 'evidence'
    or parts[2] !~ '^[0-9a-fA-F-]{36}$'
    or parts[3] !~ '^[0-9a-fA-F-]{36}\.(jpg|jpeg|png|webp)$' then
    return null;
  end if;
  submission_uuid := parts[2];
  return submission_uuid::uuid;
exception when invalid_text_representation then
  return null;
end;
$$;

create or replace function public.can_read_evidence_object(object_name text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.can_read_submission(public.evidence_submission_id(object_name));
$$;

create or replace function public.can_insert_evidence_object(object_name text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.owns_submission(public.evidence_submission_id(object_name));
$$;

grant execute on function public.is_valid_stellar_address(text) to anon, authenticated;
grant execute on function public.current_wallet_address() to anon, authenticated;
grant execute on function public.owns_request(uuid) to anon, authenticated;
grant execute on function public.owns_submission(uuid) to anon, authenticated;
grant execute on function public.can_read_submission(uuid) to anon, authenticated;
grant execute on function public.evidence_submission_id(text) to anon, authenticated;
grant execute on function public.can_read_evidence_object(text) to anon, authenticated;
grant execute on function public.can_insert_evidence_object(text) to anon, authenticated;

alter table public.profiles enable row level security;
alter table public.requests enable row level security;
alter table public.submissions enable row level security;
alter table public.evidence_files enable row level security;
alter table public.chain_transactions enable row level security;
alter table public.wallet_auth_challenges enable row level security;

grant select, insert, update on public.profiles to authenticated;
grant select on public.requests to anon, authenticated;
grant insert, update on public.requests to authenticated;
grant select, insert on public.submissions to authenticated;
grant select, insert on public.evidence_files to authenticated;
grant select on public.chain_transactions to authenticated;

create policy profiles_select_own on public.profiles
  for select to authenticated
  using (wallet_address = public.current_wallet_address());

create policy profiles_insert_own on public.profiles
  for insert to authenticated
  with check (wallet_address = public.current_wallet_address());

create policy profiles_update_own on public.profiles
  for update to authenticated
  using (wallet_address = public.current_wallet_address())
  with check (wallet_address = public.current_wallet_address());

create policy requests_public_read on public.requests
  for select to anon, authenticated
  using (
    status in ('OPEN', 'EXPIRED', 'PAID', 'REFUNDED')
    or requester_wallet = public.current_wallet_address()
  );

create policy requests_insert_own_draft on public.requests
  for insert to authenticated
  with check (
    requester_wallet = public.current_wallet_address()
    and status in ('DRAFT', 'FUNDING_PENDING')
  );

create policy requests_update_own_draft on public.requests
  for update to authenticated
  using (requester_wallet = public.current_wallet_address())
  with check (requester_wallet = public.current_wallet_address());

create policy submissions_read_own_or_requester on public.submissions
  for select to authenticated
  using (public.can_read_submission(id));

create policy submissions_insert_own_on_open_request on public.submissions
  for insert to authenticated
  with check (
    contributor_wallet = public.current_wallet_address()
    and exists (
      select 1 from public.requests
      where id = request_id
        and status = 'OPEN'
        and requester_wallet <> public.current_wallet_address()
    )
  );

create policy evidence_files_read_own_or_requester on public.evidence_files
  for select to authenticated
  using (public.can_read_submission(submission_id));

create policy evidence_files_insert_own_submission on public.evidence_files
  for insert to authenticated
  with check (public.owns_submission(submission_id));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'evidence',
  'evidence',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create policy evidence_storage_read on storage.objects
  for select to authenticated
  using (
    bucket_id = 'evidence'
    and public.can_read_evidence_object(name)
  );

create policy evidence_storage_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'evidence'
    and public.can_insert_evidence_object(name)
  );

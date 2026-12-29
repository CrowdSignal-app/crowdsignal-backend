create or replace function public.submission_request_is_open(request_uuid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.requests
    where id = request_uuid
      and status = 'OPEN'
      and expires_at > now()
      and requester_wallet <> public.current_wallet_address()
  );
$$;

grant execute on function public.submission_request_is_open(uuid) to anon, authenticated;

drop policy if exists submissions_insert_own_on_open_request on public.submissions;

create policy submissions_insert_own_on_open_request on public.submissions
  for insert to authenticated
  with check (
    contributor_wallet = public.current_wallet_address()
    and public.submission_request_is_open(request_id)
  );

drop policy if exists submissions_read_own_or_requester on public.submissions;

create policy submissions_read_own_or_requester on public.submissions
  for select to authenticated
  using (
    contributor_wallet = public.current_wallet_address()
    or public.owns_request(request_id)
  );

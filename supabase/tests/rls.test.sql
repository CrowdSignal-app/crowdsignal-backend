begin;

select plan(38);

select is(
  (select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname in
     ('profiles','requests','submissions','evidence_files','chain_transactions','wallet_auth_challenges')
     and not c.relrowsecurity),
  0,
  'RLS enabled on all client-exposed tables'
);

set local role service_role;

insert into public.requests (
  id, chain_request_id, requester_wallet, title, question, category, place_name,
  reward_stroops, expires_at, metadata_hash, status
) values
  ('11111111-1111-4111-8111-111111111111', repeat('a', 64),
   'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB',
   'Shop open now?', 'Is Sharma General Store open right now?', 'shop_open',
   'Hazratganj, Lucknow', 100000000, now() + interval '1 day', repeat('1', 64), 'OPEN'),
  ('22222222-2222-4222-8222-222222222222', repeat('b', 64),
   'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB',
   'Draft request', 'Is the counter operating today?', 'service_counter',
   'Mini Secretariat, Lucknow', 50000000, now() + interval '1 day', repeat('2', 64), 'DRAFT'),
  ('33333333-3333-4333-8333-333333333333', repeat('c', 64),
   'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD',
   'Other requester open', 'Is the road entrance blocked?', 'road_access',
   'Gomti Nagar, Lucknow', 200000000, now() + interval '1 day', repeat('3', 64), 'OPEN'),
  ('55555555-5555-4555-8555-555555555558', repeat('8', 64),
   'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD',
   'Other requester draft', 'Is the road entrance blocked?', 'road_access',
   'Gomti Nagar, Lucknow', 200000000, now() + interval '1 day', repeat('9', 64), 'DRAFT'),
  ('66666666-6666-4666-8666-666666666669', repeat('7', 64),
   'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB',
   'Expired open request', 'Is the shop open right now?', 'shop_open',
   'Hazratganj, Lucknow', 100000000, now() - interval '1 hour', repeat('7', 64), 'OPEN');

insert into public.submissions (
  id, request_id, contributor_wallet, answer, explanation
) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '11111111-1111-4111-8111-111111111111',
   'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD',
   'Yes, open', 'Saw the shutters up and customers inside.');

insert into public.evidence_files (
  id, submission_id, storage_path, mime_type, file_size_bytes
) values
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   'evidence/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb.jpg',
   'image/jpeg', 123456);

reset role;

set local role anon;
select is(
  (select count(*)::int from public.requests
   where id = '11111111-1111-4111-8111-111111111111'),
  1,
  'anon can read OPEN request'
);
select is(
  (select count(*)::int from public.requests
   where id = '22222222-2222-4222-8222-222222222222'),
  0,
  'anon cannot read DRAFT request'
);
select is(
  (select count(*)::int from public.submissions),
  0,
  'anon cannot read submissions'
);

set local role authenticated;
select set_config('request.jwt.claims',
  '{"role":"authenticated","wallet_address":"GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB"}', true);

select is(public.current_wallet_address(),
  'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB',
  'wallet identity derives from verified JWT claim');
select is(
  (select count(*)::int from public.requests
   where id = '22222222-2222-4222-8222-222222222222'),
  1,
  'requester can read own DRAFT request'
);
select is(
  (select count(*)::int from public.requests
   where id = '55555555-5555-4555-8555-555555555558'),
  0,
  'requester cannot read another requester DRAFT row'
);

select lives_ok($$
  insert into public.requests (
    id, chain_request_id, requester_wallet, title, question, category, place_name,
    reward_stroops, expires_at, metadata_hash, status
  ) values (
    '44444444-4444-4444-8444-444444444444', repeat('d', 64),
    'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB',
    'New draft', 'Is the shop open right now?', 'shop_open',
    'Aminabad, Lucknow', 100000000, now() + interval '1 day', repeat('4', 64), 'DRAFT'
  )
$$, 'requester can insert own DRAFT');

select throws_ok($$
  insert into public.requests (
    id, chain_request_id, requester_wallet, title, question, category, place_name,
    reward_stroops, expires_at, metadata_hash, status
  ) values (
    '55555555-5555-4555-8555-555555555555', repeat('e', 64),
    'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD',
    'Forged draft', 'Is the shop open right now?', 'shop_open',
    'Aminabad, Lucknow', 100000000, now() + interval '1 day', repeat('5', 64), 'DRAFT'
  )
$$, '42501', 'new row violates row-level security policy for table "requests"',
  'cannot create request for another wallet');

select throws_ok($$
  insert into public.requests (
    id, chain_request_id, requester_wallet, title, question, category, place_name,
    reward_stroops, expires_at, metadata_hash, status, funding_tx_hash
  ) values (
    '66666666-6666-4666-8666-666666666666', repeat('f', 64),
    'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB',
    'Forged funded', 'Is the shop open right now?', 'shop_open',
    'Aminabad, Lucknow', 100000000, now() + interval '1 day', repeat('6', 64),
    'OPEN', repeat('9', 64)
  )
$$, '42501', 'new row violates row-level security policy for table "requests"',
  'cannot insert forged OPEN status');

select lives_ok($$
  update public.requests set title = 'Updated draft title'
  where id = '44444444-4444-4444-8444-444444444444'
$$, 'requester can update own DRAFT title');

select throws_ok($$
  update public.requests set status = 'PAID'
  where id = '44444444-4444-4444-8444-444444444444'
$$, 'P0001', 'only service_role may set chain-confirmed or immutable request state',
  'cannot set chain-confirmed PAID status from client');

select throws_ok($$
  update public.requests set reward_stroops = 999999999
  where id = '44444444-4444-4444-8444-444444444444'
$$, 'P0001', 'only service_role may set chain-confirmed or immutable request state',
  'cannot alter reward after draft creation');

select throws_ok($$
  update public.requests set funding_tx_hash = repeat('9', 64)
  where id = '44444444-4444-4444-8444-444444444444'
$$, 'P0001', 'only service_role may set chain-confirmed or immutable request state',
  'cannot forge funding transaction hash');

select throws_ok($$
  update public.requests set last_synced_at = now()
  where id = '44444444-4444-4444-8444-444444444444'
$$, 'P0001', 'only service_role may set chain-confirmed or immutable request state',
  'cannot forge chain sync timestamp');

select throws_ok($$
  insert into public.chain_transactions (
    request_id, operation, tx_hash, status
  ) values (
    '11111111-1111-4111-8111-111111111111', 'PAYOUT', repeat('7', 64), 'CONFIRMED'
  )
$$, '42501', 'new row violates row-level security policy for table "chain_transactions"',
  'client cannot fabricate confirmed chain transaction');

select is(
  (select count(*)::int from public.chain_transactions),
  0,
  'no chain transactions readable by client'
);
select is(
  (select count(*)::int from public.wallet_auth_challenges),
  0,
  'wallet auth challenges not readable by client'
);
select throws_ok($$
  insert into public.wallet_auth_challenges (wallet_address, nonce, message, expires_at)
  values ('GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB', 'abcdefghijklmnop', 'msg', now() + interval '5 minutes')
$$, '42501', 'new row violates row-level security policy for table "wallet_auth_challenges"',
  'client cannot insert auth challenge');

select throws_ok($$
  insert into public.submissions (
    id, request_id, contributor_wallet, answer, explanation
  ) values (
    '77777777-7777-4777-8777-777777777777', '11111111-1111-4111-8111-111111111111',
    'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB',
    'Closed', 'Cannot submit to my own request.'
  )
$$, '42501', 'new row violates row-level security policy for table "submissions"',
  'requester cannot submit to own OPEN request');

select set_config('request.jwt.claims',
  '{"role":"authenticated","wallet_address":"GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC"}', true);

select lives_ok($$
  insert into public.submissions (
    id, request_id, contributor_wallet, answer, explanation
  ) values (
    'cccccccc-cccc-4ccc-8ccc-cccccccccccc', '11111111-1111-4111-8111-111111111111',
    'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC',
    'Closed', 'Shutter was down when I passed.'
  )
$$, 'contributor can submit on OPEN request');

select is(
  (select submitted_at from public.submissions
   where id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc') > now() - interval '1 minute',
  true,
  'submitted_at is server-generated'
);

select is(
  (select status from public.submissions
   where id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'),
  'SUBMITTED',
  'submission status forced to SUBMITTED on client insert'
);

select throws_ok($$
  insert into public.submissions (
    id, request_id, contributor_wallet, answer, explanation
  ) values (
    'dddddddd-dddd-4ddd-8ddd-dddddddddddd', '22222222-2222-4222-8222-222222222222',
    'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC',
    'Closed', 'Shutter was down when I passed.'
  )
$$, '42501', 'new row violates row-level security policy for table "submissions"',
  'cannot submit on DRAFT request');

select throws_ok($$
  insert into public.submissions (
    id, request_id, contributor_wallet, answer, explanation
  ) values (
    'dddddddd-dddd-4ddd-8ddd-dddddddddddd', '66666666-6666-4666-8666-666666666669',
    'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC',
    'Closed', 'Shutter was down when I passed.'
  )
$$, '42501', 'new row violates row-level security policy for table "submissions"',
  'cannot submit on expired OPEN request');

select throws_ok($$
  insert into public.submissions (
    id, request_id, contributor_wallet, answer, explanation
  ) values (
    'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee', '11111111-1111-4111-8111-111111111111',
    'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE',
    'Closed', 'Shutter was down when I passed.'
  )
$$, '42501', 'new row violates row-level security policy for table "submissions"',
  'cannot submit as another contributor');

select throws_ok($$
  insert into public.submissions (
    id, request_id, contributor_wallet, answer, explanation
  ) values (
    'ffffffff-ffff-4fff-8fff-ffffffffffff', '11111111-1111-4111-8111-111111111111',
    'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC',
    'Duplicate', 'Second submission from the same wallet.'
  )
$$, '23505', 'duplicate key value violates unique constraint "submissions_request_id_contributor_wallet_key"',
  'duplicate submission from same wallet rejected');

select is(
  (select count(*)::int from public.submissions
   where id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'),
  1,
  'contributor can read own submission'
);

select lives_ok($$
  do $inner$
  declare inserted_id uuid;
  begin
    insert into public.submissions (
      id, request_id, contributor_wallet, answer, explanation
    ) values (
      'abababab-abab-4aba-8aba-abababababab', '33333333-3333-4333-8333-333333333333',
      'GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAC',
      'Open', 'Shutters are up and customers are inside.'
    ) returning id into inserted_id;
    if inserted_id is distinct from 'abababab-abab-4aba-8aba-abababababab'::uuid then
      raise exception 'unexpected inserted id';
    end if;
  end $inner$;
$$, 'contributor can insert own submission with RETURNING (PostgREST select-after-insert)');

select lives_ok($$
  insert into public.evidence_files (
    id, submission_id, storage_path, mime_type, file_size_bytes
  ) values (
    '99999999-9999-4999-8999-999999999999', 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
    'evidence/cccccccc-cccc-4ccc-8ccc-cccccccccccc/99999999-9999-4999-8999-999999999999.webp',
    'image/webp', 65536
  )
$$, 'contributor can insert own evidence metadata');

select throws_ok($$
  insert into public.evidence_files (
    id, submission_id, storage_path, mime_type, file_size_bytes
  ) values (
    '88888888-8888-4888-8888-888888888888', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    'evidence/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/88888888-8888-4888-8888-888888888888.png',
    'image/png', 65536
  )
$$, '42501', 'new row violates row-level security policy for table "evidence_files"',
  'cannot attach evidence to another contributor submission');

select is(
  public.can_insert_evidence_object(
    'evidence/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa/88888888-8888-4888-8888-888888888888.png'
  ),
  false,
  'storage insert policy rejects evidence object path owned by another wallet'
);

select set_config('request.jwt.claims',
  '{"role":"authenticated","wallet_address":"GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB"}', true);

select is(
  (select count(*)::int from public.submissions
   where request_id = '11111111-1111-4111-8111-111111111111'),
  2,
  'requester can read submissions for own request'
);
select is(
  (select count(*)::int from public.evidence_files
   where submission_id = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc'),
  1,
  'requester can read evidence metadata for own request'
);

select set_config('request.jwt.claims',
  '{"role":"authenticated","wallet_address":"GAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAE"}', true);

select is(
  (select count(*)::int from public.submissions),
  0,
  'unrelated wallet cannot read submissions'
);
select is(
  (select count(*)::int from public.evidence_files),
  0,
  'unrelated wallet cannot read evidence metadata'
);

reset role;
select is(
  (select count(*)::int from storage.buckets
   where id = 'evidence' and not public and file_size_limit = 5242880
     and allowed_mime_types = array['image/jpeg','image/png','image/webp']),
  1,
  'private evidence bucket configured with conservative limits'
);
select is(
  (select count(*)::int from pg_policies
   where schemaname = 'storage' and tablename = 'objects'
     and policyname in ('evidence_storage_read', 'evidence_storage_insert')),
  2,
  'evidence storage RLS policies exist'
);

select finish();
rollback;

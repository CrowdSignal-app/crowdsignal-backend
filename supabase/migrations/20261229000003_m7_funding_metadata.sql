alter table public.requests
  add column evidence_guidance text
    check (evidence_guidance is null or char_length(evidence_guidance) <= 500);

alter table public.requests
  add column last_synced_at timestamptz;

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
      or new.requester_wallet is distinct from old.requester_wallet
      or new.last_synced_at is distinct from old.last_synced_at then
      raise exception 'only service_role may set chain-confirmed or immutable request state';
    end if;
  end if;
  return new;
end;
$$;

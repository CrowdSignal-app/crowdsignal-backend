# CrowdSignal — Backend (CLAUDE.md)

Working notes for Claude Code in this repository.

## Scope

- Supabase SQL migrations in `supabase/migrations/` (versioned in Git).
- Schema: `profiles`, `requests`, `submissions`, `evidence_files`,
  `chain_transactions`, `wallet_auth_challenges`.
- RLS policies and private `evidence` storage bucket policies (spec §8.4).
- Typed DB access, server-side validation, canonical metadata hash, and
  wallet ownership proof helpers in `src/`.

## Rules

- Never use floating-point for stroops.
- RLS on every client-exposed table; never rely on hiding buttons.
- A wallet address in a request body does not prove ownership — verify
  via signed challenge/session.
- Browser cannot set chain-confirmed payment state.
- Service-role and JWT secrets are server-only, never `NEXT_PUBLIC_`.
- Chain is authoritative for escrow state; DB status is a projection.
- Do not commit `.env.local` or secrets.
- Milestones are approval-gated — do only the current milestone.

## Milestone status

- Milestone 2: repo baseline (`572d4ab`).
- Milestone 4 (this commit): migrations, RLS, storage, typed access,
  validation, canonical metadata hash, wallet session helpers, tests.

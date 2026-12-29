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

## Commands

- `npm run lint` — ESLint (`eslint.config.mjs`, flat config + typescript-eslint)
- `npm run format` / `npm run format:check` — Prettier write / check
- `npm run typecheck` — `tsc --noEmit`
- `npm test` — Vitest unit tests
- `supabase test db` — pgTAP RLS/storage tests against local stack

## Milestone status

- Milestone 2: repo baseline (`c118fb0`).
- Milestone 4: migrations, RLS, storage, typed access, validation, canonical
  metadata hash, wallet session helpers, tests.
- Milestone 7: `20261229000003_m7_funding_metadata.sql` adds funding chain
  metadata (`chain_request_id`, `contract_id`, `funding_tx_hash`,
  `funded_at_stroops`, `settlement_tx_hash`).
- Milestone 8: `20261229000004_m8_submission_expiry.sql` adds
  `submission_request_is_open(uuid)` to enforce `status = 'OPEN'` and
  `expires_at > now()` on submission inserts, and lets contributors read their
  own submissions directly (needed for PostgREST `INSERT ... RETURNING`).
  Private `evidence` bucket stores JPEG/PNG/WebP <= 5 MB under
  `evidence/<submission_uuid>/<path>` with wallet-scoped storage RLS.

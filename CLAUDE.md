# CrowdSignal — Backend (CLAUDE.md)

Working notes for Claude Code in this repository.

## Scope

- Supabase SQL migrations in `supabase/migrations/` (versioned in Git).
- Schema: `profiles` (optional), `requests`, `submissions`, `evidence_files`,
  `chain_transactions` (spec §8.3).
- RLS policies and storage bucket policies (spec §8.4).
- Server-side validation helpers.

## Rules

- Never use floating-point for stroops.
- RLS on every client-exposed table; never rely on hiding buttons.
- Service-role key is server-only, never `NEXT_PUBLIC_`.
- Chain is authoritative for escrow state; DB status is a projection.
- Do not commit `.env.local` or secrets.
- Milestones are approval-gated — do only the current milestone.

## Milestone status

- Milestone 2: repo baseline (this commit).
- Milestone 4: migrations, RLS, storage.

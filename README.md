# CrowdSignal — Backend

Supabase backend for **CrowdSignal**: Postgres schema, Row Level Security,
private evidence storage, typed DB access, server-side validation, and
wallet ownership proof helpers.

> **Status:** Milestone 4 — schema/RLS/storage and reference server helpers.
> No Testnet contract is deployed yet; no hosted Supabase project is attached.

## Prerequisites

- Supabase CLI 3.8.0+ (`brew install supabase/tap/supabase`)
- Docker for the local Supabase stack
- Node 22+ (tested on Node 25.8.1)

## Local development

Local Supabase config uses isolated ports to avoid colliding with other
local stacks: API `54421`, DB `54422`, Studio `54423`, SMTP `54424`.

```bash
supabase start
supabase db reset
supabase test db      # 34 pgTAP RLS/storage assertions
npm install
npm run lint
npm run format:check
npm run typecheck
npm test              # 17 Vitest unit assertions
```

## Commands

| Command                | Purpose                                            |
| ---------------------- | -------------------------------------------------- |
| `npm run lint`         | ESLint flat config (`eslint .`, TypeScript rules)  |
| `npm run typecheck`    | TypeScript strict type-check (`tsc --noEmit`)      |
| `npm test`             | Unit tests (`vitest run`)                          |
| `npm run format`       | Prettier write across the repo                     |
| `npm run format:check` | Prettier check (CI-friendly, fails on unformatted) |

ESLint uses flat config (`eslint.config.mjs` with `@eslint/js`, `typescript-eslint`, and `eslint-config-prettier`), ignoring `node_modules/`, `supabase/.temp/`, and build output.

`supabase status` prints local URLs, anon/service-role keys, and the local
`JWT_SECRET`. Never commit those values.

## Layout

```
supabase/
  migrations/   # versioned SQL schema, constraints, RLS, storage policies
  tests/        # pgTAP RLS and access-boundary tests
src/
  types.ts          # generated-style Database types matching migrations
  validation.ts     # request/submission/evidence validators, stroops as integer
  metadata.ts       # canonical metadata serialization + SHA-256 commitment
  wallet-session.ts # challenge creation, SEP-53 signature verification, HS256 JWT
  supabase.ts       # typed server-only Supabase client factories
tests/              # Vitest unit tests
```

## Wallet ownership proof (server-side reference)

1. Server inserts a short-lived row in `public.wallet_auth_challenges`
   (nonce, message, `expires_at`, `consumed_at = null`).
2. Wallet signs the exact message via Freighter `signMessage` (SEP-53).
3. Server atomically consumes the unused, unexpired challenge and verifies
   the signature with `@stellar/stellar-sdk` `Keypair.verifyMessage`.
4. Server mints a short-lived HS256 JWT signed with `SUPABASE_JWT_SECRET`
   containing `role: "authenticated"`, `sub`, and `wallet_address`, sent to
   the browser as an httpOnly session cookie.
5. PostgREST/RLS reads `public.current_wallet_address()` from the verified
   `request.jwt.claims`; client-supplied wallet addresses are never trusted.

Frontend `/api/auth/*` endpoints are implemented in Milestone 6.

## Ground rules (from the spec)

- Enable RLS on all client-exposed tables.
- Service-role key and JWT secret are server-only; never expose in `NEXT_PUBLIC_`.
- Browser cannot set chain-confirmed payment state (`protect_chain_state`).
- Never use floating-point for stroops.
- Never commit `.env.local` or secrets.

## Related repositories

- [`crowdsignal-frontend`](https://github.com/CrowdSignal-app/crowdsignal-frontend)
- [`crowdsignal-contracts`](https://github.com/CrowdSignal-app/crowdsignal-contracts)
- [`crowdsignal-docs`](https://github.com/CrowdSignal-app/crowdsignal-docs)

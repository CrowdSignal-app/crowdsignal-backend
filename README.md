# CrowdSignal — Backend

[![CI](https://github.com/CrowdSignal-app/crowdsignal-backend/actions/workflows/ci.yml/badge.svg)](https://github.com/CrowdSignal-app/crowdsignal-backend/actions)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](./LICENSE)

Supabase backend for **CrowdSignal**: Postgres schema, Row Level Security, private evidence storage, typed DB access, server-side validation, and wallet ownership proof helpers.

---

## Status

> **Milestone 10 complete**: Security hardening applied, 39/39 database tests passing.

| Component | Status |
|-----------|--------|
| **Database Schema** | ✅ Complete |
| **RLS Policies** | ✅ Complete |
| **Evidence Storage** | ✅ Private bucket with policies |
| **Validation** | ✅ Server-side validators |
| **Wallet Sessions** | ✅ SEP-53 challenge flow |

---

## Repository Links

| Repository | Description | URL |
|------------|-------------|-----|
| **Frontend** | Next.js React application | https://github.com/CrowdSignal-app/crowdsignal-frontend |
| **Backend** | Supabase schema, migrations, RLS policies | https://github.com/CrowdSignal-app/crowdsignal-backend |
| **Contracts** | Soroban Rust escrow contract | https://github.com/CrowdSignal-app/crowdsignal-contracts |
| **Docs** | Documentation, security model, architecture | https://github.com/CrowdSignal-app/crowdsignal-docs |

---

## Local Development

Local Supabase config uses isolated ports to avoid colliding with other stacks:
- API: `54421`
- DB: `54422`

```bash
# Start local Supabase stack
supabase start

# Reset database (apply migrations)
supabase db reset

# Run pgTAP database tests (39 assertions)
supabase test db

# Run unit tests
npm install
npm test              # 17 Vitest assertions

# Lint and type check
npm run lint
npm run typecheck
```

---

## Database Migrations

```
supabase/migrations/
├── 20261228000001_initial_schema.sql         # Profiles, requests, submissions
├── 20261228000002_rls_and_storage.sql        # RLS policies, storage bucket
├── 20261229000003_m7_funding_metadata.sql    # Funding chain metadata
├── 20261229000004_m8_submission_expiry.sql  # Submission expiry enforcement
└── 20261229000005_m10_security_hardening.sql # Security constraints, triggers
```

---

## Row Level Security (RLS)

All client-exposed tables have RLS enabled:

| Table | Anon Access | Authenticated Access |
|-------|-------------|---------------------|
| `requests` | Read OPEN/EXPIRED/PAID/REFUNDED | Read/write own DRAFT, read submissions |
| `submissions` | None | Read own, contribute to own request |
| `evidence_files` | None | Read own evidence, insert own |
| `chain_transactions` | None | None (service-role only) |
| `wallet_auth_challenges` | None | None (service-role only) |

---

## Wallet Ownership Proof (Server-side)

1. Server inserts a short-lived row in `public.wallet_auth_challenges`
2. Wallet signs the exact message via Freighter `signMessage` (SEP-53)
3. Server atomically consumes the unused challenge via `UPDATE ... WHERE consumed_at IS NULL`
4. Server mints a short-lived HS256 JWT with `wallet_address` claim
5. PostgREST/RLS reads `current_wallet_address()` from verified claims

See `src/wallet-session.ts` and `src/supabase.ts` for implementations.

---

## Environment Variables

| Variable | Exposure | Purpose |
|----------|----------|---------|
| `SUPABASE_URL` | Server-only | Supabase API endpoint |
| `SUPABASE_SERVICE_ROLE_KEY` | Server-only | Admin operations |
| `SUPABASE_JWT_SECRET` | Server-only | HS256 JWT signing |

---

## Ground Rules

- Enable RLS on all client-exposed tables
- Service-role key and JWT secret are server-only; never expose in `NEXT_PUBLIC_`
- Browser cannot set chain-confirmed payment state
- Never use floating-point for stroops (integer arithmetic only)
- Never commit `.env.local` or secrets

---

## License

MIT — See [LICENSE](./LICENSE) for details.
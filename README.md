# CrowdSignal — Backend

Supabase backend for **CrowdSignal**: Postgres schema, Row Level Security,
storage configuration, and server-side validation.

> **Status:** Milestone 2 scaffold — repository baseline only. Migrations,
> schema, RLS, and storage policies are built in Milestone 4.

## Prerequisites

- Supabase CLI (install: `brew install supabase/tap/supabase`) — not yet
  installed on the current machine.
- Docker (present) for local Supabase stack.

## Layout

```
supabase/
  migrations/   # versioned SQL migrations (added in Milestone 4)
```

## Ground rules (from the spec)

- Enable RLS on all client-exposed tables.
- Service-role key is server-only; never expose it in browser code.
- A wallet address in a request body does not prove ownership — verify
  via signed challenge/session.
- Browser cannot set chain-confirmed payment state.
- Never use floating-point for stroops.
- Never commit `.env.local` or secrets.

## Related repositories

- [`crowdsignal-frontend`](https://github.com/CrowdSignal-app/crowdsignal-frontend)
- [`crowdsignal-contracts`](https://github.com/CrowdSignal-app/crowdsignal-contracts)
- [`crowdsignal-docs`](https://github.com/CrowdSignal-app/crowdsignal-docs)

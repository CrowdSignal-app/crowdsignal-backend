import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "./types.js";

export type TypedSupabaseClient = SupabaseClient<Database>;

export function createServiceClient(): TypedSupabaseClient {
  if (typeof window !== "undefined")
    throw new Error("service-role client is server-only");
  const url = process.env.SUPABASE_URL;
  const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !serviceRoleKey)
    throw new Error("SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are required");
  return createClient<Database>(url, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

export function createWalletSessionClient(
  walletSessionToken: string,
): TypedSupabaseClient {
  if (typeof window !== "undefined")
    throw new Error("wallet session client is server-only");
  const url = process.env.SUPABASE_URL;
  const anonKey =
    process.env.SUPABASE_ANON_KEY ?? process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !anonKey)
    throw new Error("SUPABASE_URL and SUPABASE_ANON_KEY are required");
  if (!walletSessionToken) throw new Error("wallet session token is required");
  return createClient<Database>(url, anonKey, {
    global: { headers: { Authorization: `Bearer ${walletSessionToken}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

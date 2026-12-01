// Public Supabase settings. The publishable key is safe in the browser: every
// table is protected by RLS and every staff function checks role and MFA.
export const SUPABASE_URL = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
export const SUPABASE_KEY = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY ?? "";

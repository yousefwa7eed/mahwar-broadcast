import { createClient } from '@supabase/supabase-js';

const url = (import.meta.env.VITE_SUPABASE_URL as string | undefined)?.trim();
const key = (import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined)?.trim();

export const envOk = Boolean(url && key);
export const projectRef = url?.match(/https:\/\/([a-z0-9]+)\.supabase\.co/)?.[1] ?? '—';

export const supabase = createClient(url ?? 'http://127.0.0.1:9', key ?? 'missing', {
  auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: false },
});
